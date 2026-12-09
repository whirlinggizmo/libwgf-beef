"""The Beef binding: libwgf's C API declared in Beef, written by tools/gen_binding.py from
libwgf's API (binding/libwgf-api.json). Standard library only.

Beef doesn't read C headers, so the binding declares everything itself (README.md, "How the
types cross", describes each):
  - each kind of handle, wgf_handle_t and wgf_color_t as a typealias of uint32 (0 is none);
  - each struct (the math values) as a [CRepr] struct with the header's fields, so it is
    laid out as C lays it out;
  - each enum as a Beef enum over int32, its values also constants in Wgf.Api under their C
    names, so `using static Wgf.Api;` lets an application write WGF_KEY_SPACE as C does; a
    flags enum's ("flags": true, wgf_*_flag_t) constants are uint32, combined with | and passed
    to the calls that take its flags as a number (WGF_WINDOW_FLAG_MSAA | WGF_WINDOW_FLAG_VSYNC_OFF);
  - each numeric #define as a constant, and each stock color (WGF_COLOR_RED, a call in C) as
    a property that calls wgf_color_get;
  - each exported call as a [CLink] extern under its C name;
  - each `static inline` call (the math) through a C shim, binding/Wgf/wgf_inline.c, which
    the Wgf project compiles: one exported wrapper a call, named wgfbeef_<name>, which the
    extern links to. With link-time optimization the wrapper inlines away again.
Not bound: variadic calls (wgf_log_format) and function-like macros (wgf_log_info, ...).
A parameter named like a Beef keyword gets a trailing underscore.
"""
from pathlib import Path

# C spellings to Beef's: what the headers use (a new one stops the generator, named)
NUMBERS = {
    'void': 'void', 'bool': 'bool', 'char': 'char8', 'float': 'float', 'double': 'double',
    'int': 'int32', 'unsigned int': 'uint32', 'unsigned char': 'uint8', 'size_t': 'uint',
    'int8_t': 'int8', 'uint8_t': 'uint8', 'int16_t': 'int16', 'uint16_t': 'uint16', 'int32_t': 'int32',
    'uint32_t': 'uint32', 'int64_t': 'int64', 'uint64_t': 'uint64',
}

# names Beef reserves, which a parameter can't be named
KEYWORDS = {
    'abstract', 'alignof', 'alloctype', 'append', 'as', 'asm', 'base', 'box', 'break', 'case', 'catch',
    'checked', 'class', 'comptype', 'concrete', 'const', 'continue', 'decltype', 'default', 'defer',
    'delegate', 'delete', 'do', 'else', 'enum', 'explicit', 'extension', 'extern', 'false', 'finally',
    'fixed', 'for', 'function', 'if', 'implicit', 'in', 'interface', 'internal', 'is', 'isconst', 'let',
    'mixin', 'mut', 'namespace', 'new', 'null', 'nullable', 'offsetof', 'operator', 'out', 'override',
    'params', 'private', 'protected', 'public', 'readonly', 'ref', 'repeat', 'rettype', 'return', 'scope',
    'sealed', 'sizeof', 'static', 'strideof', 'struct', 'switch', 'this', 'throw', 'true', 'try',
    'typealias', 'typeof', 'unchecked', 'unsafe', 'using', 'var', 'virtual', 'volatile', 'where', 'while',
}

SHIM_PREFIX = 'wgfbeef_'


class BeefError(Exception):
    pass


def beef_type(spelling, api, where):
    """A C type as the header spells it, in Beef: libwgf's own names kept, numbers mapped,
    `const` dropped (Beef doesn't have a const pointee), pointers carried."""
    text = spelling.strip().replace('const ', '').replace(' const', '')
    stars = text.count('*')
    base = text.replace('*', '').strip()
    if base in api.typedefs or base in api.structs or base in api.enums:
        name = base
    elif base in NUMBERS:
        name = NUMBERS[base]
    else:
        raise BeefError(f"{where}: C type `{spelling}` doesn't have a Beef type")
    return name + '*' * stars


def c_type(spelling):
    """A C type as the shim writes it: the header's spelling, tidied."""
    return ' '.join(spelling.split())


def doc_lines(doc, indent):
    return ''.join(f'{indent}/// {line}'.rstrip() + '\n' for line in doc.strip().splitlines()) if doc.strip() else ''


def param_name(name):
    return name + '_' if name in KEYWORDS else name


def bindable(fn):
    return (not fn.variadic) and (fn.static or fn.exported)


def comment_lines(text, indent=''):
    return ''.join(f'{indent}// {line}'.rstrip() + '\n' for line in text.strip().splitlines())


def header_file(header):
    """A header's Beef file, beside Api.bf: libwgf/gfx/include/wgf_sprite.h -> wgf_sprite.bf."""
    return Path(header).stem + '.bf'


def write_beef(api, mark):
    """binding/Wgf/src's files, {file name: text}: Api.bf, which declares the Api class, and a file
    a header (header_file), each with what that header declares, so a header's overview, types,
    enums, constants and calls are read in one file: the one llms.txt links."""
    files = {'Api.bf': ''.join([
        f'// {mark}\n',
        '//\n',
        "// libwgf's C API for Beef (tools/beefbinding.py describes how it is declared). An application depends on\n",
        "// the Wgf project and writes `using Wgf; using static Wgf.Api;` to call libwgf by its C names. Each\n",
        "// header's declarations are in a file of its own, named for it (wgf_sprite.h's in wgf_sprite.bf);\n",
        "// llms.txt, at the repository's root, indexes them by what a game does.\n\n",
        'namespace Wgf;\n\n',
        "/// libwgf's calls, constants and stock colors under their C names. Each header's file extends it.\n",
        'public static class Api\n{\n}\n'])}
    by_header = {}
    for name, fn in api.functions.items():
        by_header.setdefault(fn.header, []).append((fn.place, name))
    for header in api.headers:
        info = api.header_info.get(header, {})
        # the header's name, then its overview (or, without one, its purpose: llms.txt's line)
        about = info.get('overview') or info.get('purpose') or ''
        out = [f'// {mark}\n', '//\n', f'// {Path(header).name}\n']
        if about:
            out.append('//\n' + comment_lines(about))
        out.append('\nusing System;\n\nnamespace Wgf;\n')

        for name, (target, h) in api.typedefs.items():
            if h != header:
                continue
            out.append('\n' + doc_lines(api.type_docs.get(name, ''), ''))
            if '(' in target:  # a function pointer: only void (*)(void *) so far
                if target.replace(' ', '') != 'void(*)(void*)':
                    raise BeefError(f"{name}: function pointer `{target}` doesn't have a Beef type")
                out.append(f'public typealias {name} = function void(void* user);\n')
            elif target in api.typedefs:
                out.append(f'public typealias {name} = {target};\n')
            elif target in NUMBERS:
                out.append(f'public typealias {name} = {NUMBERS[target]};\n')
            else:
                raise BeefError(f"{name}: typedef target `{target}` doesn't have a Beef type")

        for name, struct in api.structs.items():
            if struct['header'] != header:
                continue
            out.append('\n' + doc_lines(struct.get('doc', ''), ''))
            out.append(f'[CRepr]\npublic struct {name}\n{{\n')
            for field in struct['fields']:
                t = beef_type(field['type'], api, f'{name}.{field["name"]}')
                if field['count'] > 0:
                    t = f'{t}[{field["count"]}]'
                out.append(f'\tpublic {t} {field["name"]};\n')
            out.append('}\n')

        enums = [(name, e) for name, e in api.enums.items() if e.header == header]
        for name, enum in enums:
            out.append('\n' + doc_lines(api.type_docs.get(name, '') or enum.doc, ''))
            out.append(f'[AllowDuplicates]\npublic enum {name} : int32\n{{\n')
            for value, number in enum.values:
                out.append(f'\t{value} = {number},\n')
            out.append('}\n')

        members = []
        if enums:
            members.append('\t// each enum value, under its C name\n')
            for name, enum in enums:
                for value, number in enum.values:
                    if enum.flags:  # combined with | and passed as the number C's calls take
                        members.append(f'\tpublic const uint32 {value} = {number};\n')
                    else:
                        members.append(f'\tpublic const {name} {value} = .{value};\n')
        defines = [(n, v) for n, (v, h) in api.defines.items() if h == header]
        for name, value in defines:
            value = value.strip()
            if value.isdigit():
                members.append(f'\tpublic const int32 {name} = {value};\n')
            elif value.startswith('wgf_color_get(') and value.endswith(')'):
                stock = value[len('wgf_color_get('):-1]
                if stock not in api.enum_values:
                    raise BeefError(f"{name}: {stock} isn't an enum value")
                members.append(f'\tpublic static wgf_color_t {name} => wgf_color_get(.{stock});\n')
        for _, name in sorted(by_header.get(header, [])):
            fn = api.functions[name]
            if not bindable(fn):
                continue
            members.append('\n' + doc_lines(fn.doc, '\t'))
            params = ', '.join(f'{beef_type(p.type, api, name)} {param_name(p.name)}' for p in fn.params)
            returns = beef_type(fn.returns, api, name)
            link = f'[LinkName("{SHIM_PREFIX}{name[len("wgf_"):]}")]' if fn.static else '[CLink]'
            members.append(f'\t{link}\n\tpublic static extern {returns} {name}({params});\n')
        if members:
            out.append('\nextension Api\n{\n' + ''.join(members).lstrip('\n') + '}\n')
        files[header_file(header)] = ''.join(out)
    return files


def write_shim(api, mark):
    """binding/Wgf/wgf_inline.c's text: each `static inline` call, exported."""
    out = [f'// {mark}\n',
           '//\n',
           "// libwgf's `static inline` calls (the math) exported, one wrapper each, for the Beef binding's\n",
           '// externs to link to (tools/beefbinding.py). Compiled with a staged variant\'s include/.\n\n']
    for header in api.headers:
        out.append(f'#include <{Path(header).name}>\n')
    out.append('\n')
    for name, fn in api.functions.items():
        if not (fn.static and bindable(fn)):
            continue
        params = ', '.join(f'{c_type(p.type)} {p.name}' for p in fn.params) or 'void'
        args = ', '.join(p.name for p in fn.params)
        returns = c_type(fn.returns)
        body = f'{name}({args});' if returns == 'void' else f'return {name}({args});'
        out.append(f'{returns} {SHIM_PREFIX}{name[len("wgf_"):]}({params}) {{ {body} }}\n')
    return ''.join(out)
