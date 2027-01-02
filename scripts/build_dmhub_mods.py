"""Build the supported mod set, retaining three pre-build snapshots."""
import runpy
from dmhub_build import ROOT, expand, ascii_lua, backup

if __name__ == '__main__':
    print('Backup:', backup().relative_to(ROOT.parent))
    for name in ('sheet', 'room', 'token_checks'):
        runpy.run_path(str(ROOT / f'build_dmhub_{name}.py'), run_name='__main__')
    for name in ('Bridge', 'Audio'):
        target = ROOT / f'SessionLab{name}_Main.lua'
        target.write_text('-- ASCII installable source.\n' + ascii_lua(expand(f'SessionLab{name}_Source.lua')),
                          encoding='ascii', newline='\n')
        print(target.name)
