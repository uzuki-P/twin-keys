Iterable<String> panelRows(int side, bool uniform) sync* {
  yield* rows[side];
  if (side == 1) {
    // The key after the arrow cluster balances the extra width of right Shift.
    yield uniform ? 'Space Alt Ctrl ← ↓ →' : 'Space Alt ← ↓ → Ctrl';
  }
}

const rows = [
  [
    'Esc ` 1 2 3 4 5',
    'Tab Q W E R T',
    'Caps A S D F G',
    'Shift Z X C V B',
    'Ctrl Fn Win Alt Space',
  ],
  [
    '6 7 8 9 0 - = Back',
    'Y U I O P [ ] \\ Del',
    "H J K L ; ' Enter",
    'N M , . / ↑ Shift',
  ],
];

const symbols = {
  '`': '~',
  '1': '!',
  '2': '@',
  '3': '#',
  '4': r'$',
  '5': '%',
  '6': '^',
  '7': '&',
  '8': '*',
  '9': '(',
  '0': ')',
  '-': '_',
  '=': '+',
  '[': '{',
  ']': '}',
  '\\': '|',
  ';': ':',
  "'": '"',
  ',': '<',
  '.': '>',
  '/': '?',
};

const functions = {
  '1': 'F1',
  '2': 'F2',
  '3': 'F3',
  '4': 'F4',
  '5': 'F5',
  '6': 'F6',
  '7': 'F7',
  '8': 'F8',
  '9': 'F9',
  '0': 'F10',
  '-': 'F11',
  '=': 'F12',
  '←': 'Home',
  '→': 'End',
  '↑': 'PgUp',
  '↓': 'PgDn',
  'Del': 'Ins',
  'Back': 'PrtSc',
};

const modifiers = {'Shift', 'Ctrl', 'Alt', 'Win', 'Fn'};
const codes = {
  'Esc': 27,
  'Back': 8,
  'Tab': 9,
  'Enter': 13,
  'Caps': 20,
  'Shift': 16,
  'Ctrl': 17,
  'Alt': 18,
  'Win': 91,
  'Del': 46,
  'Space': 32,
  '←': 37,
  '↑': 38,
  '→': 39,
  '↓': 40,
  'PgUp': 33,
  'PgDn': 34,
  'End': 35,
  'Home': 36,
  'Ins': 45,
  'PrtSc': 44,
  ';': 186,
  '=': 187,
  ',': 188,
  '-': 189,
  '.': 190,
  '/': 191,
  '`': 192,
  '[': 219,
  '\\': 220,
  ']': 221,
  "'": 222,
};
int vk(String key) =>
    codes[key] ??
    (key.length == 1 ? key.codeUnitAt(0) : 111 + int.parse(key.substring(1)));

double units(String label) => switch (label) {
  'Space' => 3,
  'Enter' || 'Shift' => 2,
  'Tab' || 'Caps' || 'Back' => 1.5,
  _ => 1,
};
