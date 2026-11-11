uint bitfieldExtract(uint bitfield, uint ofs, uint length) {
    if (length == 0) {
        return 0;
    }
    else if (length + ofs < 32) {
        uint t = bitfield << (32-(length + ofs));
        t = t >> (32 - length);
        return t;
    }
    else {
        return (bitfield >> ofs);
    }
}
