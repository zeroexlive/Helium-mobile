/// Persian-first bilingual strings. [fa] selects Persian (RTL);
/// otherwise English (LTR). Action identity never depends on labels:
/// controls carry stable route.action keys (see UI_ACTION_MATRIX.md).
String tr(bool fa, String faText, String enText) => fa ? faText : enText;
