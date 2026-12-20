"""Run three isolated Swift Testing checks on Linux with Swift 6.1 and Pillow.
Use an optional path to a different RouteScanner.swift for a negative control.
Only the generated temporary package uses the RGBA adapter and Linux conformances.
"""
from pathlib import Path
import sys, subprocess, tempfile
from PIL import Image, ImageDraw

here = Path(__file__).resolve().parent
app = here.parents[1]
def read(f):
    return (app / f).read_text()

tmp = tempfile.TemporaryDirectory()
p = Path(tmp.name)
(p/'Tests').mkdir()
(p/'Package.swift').write_text("""// swift-tools-version: 5.10
import PackageDescription
let package = Package(name:"Probe", targets:[.testTarget(name:"Probe",path:"Tests")])
""")
(p/'Tests/Adapter.swift').write_text((here/'Adapter.swift.txt').read_text())
s = Path(sys.argv[1]).read_text() if len(sys.argv)>1 else read('Climbing App/Analysis/RouteScanner.swift')
# Remove unrelated Apple-framework entry points and substitute pixel decoding.
for start, end, replacement in [
    ('import CoreGraphics','enum RouteScanner {',''),
    ('    static func onTheWall(_ swatches','    // MARK: Reading the wall',''),
    ('    static func readGrades','    struct Tag:',''),
    ('    /// Everything written on the wall','    static func grades',''),
    ('        var buffer = [UInt8](repeating: 0, count: w * h * 4)','        width = w; height = h;', '        let buffer = image.resized(w,h)\n')
]:
    i = s.index(start)
    s = s[:i] + replacement + s[s.index(end,i):]
h=read('Climbing App/Analysis/HoldShapeEngine.swift').split('    static func classify')[0].replace('import CoreGraphics','')+'}\n'
e=read('Climbing App/Models/ClimbNotes.swift').split('enum HoldType:')[1].split('        var label')[0]
(p/'Tests/Scan.swift').write_text(s+'\nenum ClimbNotes {enum HoldType:'+e+'}}\n'+h)
o=read('Climbing AppTests/OutlineTests.swift')
t=read('Climbing AppTests/RouteIntelligenceTests.swift')
checks='import Testing\nimport Foundation\nstruct Checks {\n'+o[o.index('    private func area'):o.index('\n    }',o.index('    private func area'))+6]
checks+='\n @Test func chalk() throws {\n func wall(chalked:Bool) throws -> CGImage {try CGImage(chalked ? "used":"clean",1680,1680)}\n'+o[o.index('        let pink = Lab',o.index('func chalkOnAHoldIsInside')):].split('\n    }')[0].replace('        // The chalked','        print("area ratio",area(used.outline)/area(clean.outline),"width ratio",used.rect.width/clean.rect.width)\n        // The chalked')+'\n}\n'
for name,file,w,ht in [('realWallAssessments','wall2',1206,2094),('realWallRecovery','gymwall',1200,900)]:
 b=t[t.index('    @Test func '+name):].split('\n    }')[0]
 checks+=b.split('        let data')[0]+'        let image = try CGImage("'+file+'",'+str(w)+','+str(ht)+')\n'+'\n'.join(b.splitlines()[3:])+'\n}\n'
 (p/file).write_bytes(Image.open(app/'Climbing AppTests/Fixtures'/(file+'.jpg')).convert('RGBA').tobytes())
(p/'Tests/Checks.swift').write_text(checks+'}\n')
im=Image.new('RGBA',(1600,1600),(140,140,140))
d=ImageDraw.Draw(im)
def save(name):
 out=Image.new('RGBA',(1680,1680),(140,140,140))
 out.paste(im.resize((400,400),Image.Resampling.BOX),(640,640))
 (p/name).write_bytes(out.tobytes())
d.ellipse((400,480,1199,1119),(237,77,143))
save('clean')
d.ellipse((640,400,1239,759),(237,237,237))
save('used')
subprocess.run(['swift','test'],cwd=p,check=True)
