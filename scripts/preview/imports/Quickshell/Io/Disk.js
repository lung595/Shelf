.pragma library

// The FileView stand-in's pretend disk: path -> text. A test puts files here and reads back
// what was written; writes counts every setText, so a test sees an unchanged text was not saved.
var files = {};
var writes = 0;
