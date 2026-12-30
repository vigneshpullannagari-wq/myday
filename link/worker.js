// node_modules/uqr/dist/index.mjs
var QrCodeDataType = /* @__PURE__ */ ((QrCodeDataType2) => {
  QrCodeDataType2[QrCodeDataType2["Border"] = -1] = "Border";
  QrCodeDataType2[QrCodeDataType2["Data"] = 0] = "Data";
  QrCodeDataType2[QrCodeDataType2["Function"] = 1] = "Function";
  QrCodeDataType2[QrCodeDataType2["Position"] = 2] = "Position";
  QrCodeDataType2[QrCodeDataType2["Timing"] = 3] = "Timing";
  QrCodeDataType2[QrCodeDataType2["Alignment"] = 4] = "Alignment";
  return QrCodeDataType2;
})(QrCodeDataType || {});
var LOW = [0, 1];
var MEDIUM = [1, 0];
var QUARTILE = [2, 3];
var HIGH = [3, 2];
var EccMap = {
  L: LOW,
  M: MEDIUM,
  Q: QUARTILE,
  H: HIGH
};
var NUMERIC_REGEX = /^\d*$/;
var ALPHANUMERIC_REGEX = /^[A-Z0-9 $%*+./:-]*$/;
var ALPHANUMERIC_CHARSET = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:";
var MIN_VERSION = 1;
var MAX_VERSION = 40;
var PENALTY_N1 = 3;
var PENALTY_N2 = 3;
var PENALTY_N3 = 40;
var PENALTY_N4 = 10;
var ECC_CODEWORDS_PER_BLOCK = [
  // Version: (note that index 0 is for padding, and is set to an illegal value)
  // 0,  1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40    Error correction level
  [-1, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
  // Low
  [-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
  // Medium
  [-1, 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
  // Quartile
  [-1, 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]
  // High
];
var NUM_ERROR_CORRECTION_BLOCKS = [
  // Version: (note that index 0 is for padding, and is set to an illegal value)
  // 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40    Error correction level
  [-1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
  // Low
  [-1, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
  // Medium
  [-1, 1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68],
  // Quartile
  [-1, 1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81]
  // High
];
var QrCode = class {
  /* -- Constructor (low level) and fields -- */
  // Creates a new QR Code with the given version number,
  // error correction level, data codeword bytes, and mask number.
  // This is a low-level API that most users should not use directly.
  // A mid-level API is the encodeSegments() function.
  constructor(version, ecc, dataCodewords, msk) {
    this.version = version;
    this.ecc = ecc;
    if (version < MIN_VERSION || version > MAX_VERSION)
      throw new RangeError("Version value out of range");
    if (msk < -1 || msk > 7)
      throw new RangeError("Mask value out of range");
    this.size = version * 4 + 17;
    const row = Array.from({ length: this.size }).fill(false);
    for (let i = 0; i < this.size; i++) {
      this.modules.push(row.slice());
      this.types.push(row.map(() => 0));
    }
    this.drawFunctionPatterns();
    const allCodewords = this.addEccAndInterleave(dataCodewords);
    this.drawCodewords(allCodewords);
    if (msk === -1) {
      let minPenalty = 1e9;
      for (let i = 0; i < 8; i++) {
        this.applyMask(i);
        this.drawFormatBits(i);
        const penalty = this.getPenaltyScore();
        if (penalty < minPenalty) {
          msk = i;
          minPenalty = penalty;
        }
        this.applyMask(i);
      }
    }
    this.mask = msk;
    this.applyMask(msk);
    this.drawFormatBits(msk);
  }
  /* -- Fields -- */
  // The width and height of this QR Code, measured in modules, between
  // 21 and 177 (inclusive). This is equal to version * 4 + 17.
  size;
  // The index of the mask pattern used in this QR Code, which is between 0 and 7 (inclusive).
  // Even if a QR Code is created with automatic masking requested (mask = -1),
  // the resulting object still has a mask value between 0 and 7.
  mask;
  // The modules of this QR Code (false = light, true = dark).
  // Immutable after constructor finishes. Accessed through getModule().
  modules = [];
  types = [];
  /* -- Accessor methods -- */
  // Returns the color of the module (pixel) at the given coordinates, which is false
  // for light or true for dark. The top left corner has the coordinates (x=0, y=0).
  // If the given coordinates are out of bounds, then false (light) is returned.
  getModule(x, y) {
    return x >= 0 && x < this.size && y >= 0 && y < this.size && this.modules[y][x];
  }
  /* -- Private helper methods for constructor: Drawing function modules -- */
  // Reads this object's version field, and draws and marks all function modules.
  drawFunctionPatterns() {
    for (let i = 0; i < this.size; i++) {
      this.setFunctionModule(6, i, i % 2 === 0, QrCodeDataType.Timing);
      this.setFunctionModule(i, 6, i % 2 === 0, QrCodeDataType.Timing);
    }
    this.drawFinderPattern(3, 3);
    this.drawFinderPattern(this.size - 4, 3);
    this.drawFinderPattern(3, this.size - 4);
    const alignPatPos = this.getAlignmentPatternPositions();
    const numAlign = alignPatPos.length;
    for (let i = 0; i < numAlign; i++) {
      for (let j = 0; j < numAlign; j++) {
        if (!(i === 0 && j === 0 || i === 0 && j === numAlign - 1 || i === numAlign - 1 && j === 0))
          this.drawAlignmentPattern(alignPatPos[i], alignPatPos[j]);
      }
    }
    this.drawFormatBits(0);
    this.drawVersion();
  }
  // Draws two copies of the format bits (with its own error correction code)
  // based on the given mask and this object's error correction level field.
  drawFormatBits(mask) {
    const data = this.ecc[1] << 3 | mask;
    let rem = data;
    for (let i = 0; i < 10; i++)
      rem = rem << 1 ^ (rem >>> 9) * 1335;
    const bits = (data << 10 | rem) ^ 21522;
    for (let i = 0; i <= 5; i++)
      this.setFunctionModule(8, i, getBit(bits, i));
    this.setFunctionModule(8, 7, getBit(bits, 6));
    this.setFunctionModule(8, 8, getBit(bits, 7));
    this.setFunctionModule(7, 8, getBit(bits, 8));
    for (let i = 9; i < 15; i++)
      this.setFunctionModule(14 - i, 8, getBit(bits, i));
    for (let i = 0; i < 8; i++)
      this.setFunctionModule(this.size - 1 - i, 8, getBit(bits, i));
    for (let i = 8; i < 15; i++)
      this.setFunctionModule(8, this.size - 15 + i, getBit(bits, i));
    this.setFunctionModule(8, this.size - 8, true);
  }
  // Draws two copies of the version bits (with its own error correction code),
  // based on this object's version field, iff 7 <= version <= 40.
  drawVersion() {
    if (this.version < 7)
      return;
    let rem = this.version;
    for (let i = 0; i < 12; i++)
      rem = rem << 1 ^ (rem >>> 11) * 7973;
    const bits = this.version << 12 | rem;
    for (let i = 0; i < 18; i++) {
      const color = getBit(bits, i);
      const a = this.size - 11 + i % 3;
      const b = Math.floor(i / 3);
      this.setFunctionModule(a, b, color);
      this.setFunctionModule(b, a, color);
    }
  }
  // Draws a 9*9 finder pattern including the border separator,
  // with the center module at (x, y). Modules can be out of bounds.
  drawFinderPattern(x, y) {
    for (let dy = -4; dy <= 4; dy++) {
      for (let dx = -4; dx <= 4; dx++) {
        const dist = Math.max(Math.abs(dx), Math.abs(dy));
        const xx = x + dx;
        const yy = y + dy;
        if (xx >= 0 && xx < this.size && yy >= 0 && yy < this.size)
          this.setFunctionModule(xx, yy, dist !== 2 && dist !== 4, QrCodeDataType.Position);
      }
    }
  }
  // Draws a 5*5 alignment pattern, with the center module
  // at (x, y). All modules must be in bounds.
  drawAlignmentPattern(x, y) {
    for (let dy = -2; dy <= 2; dy++) {
      for (let dx = -2; dx <= 2; dx++) {
        this.setFunctionModule(
          x + dx,
          y + dy,
          Math.max(Math.abs(dx), Math.abs(dy)) !== 1,
          QrCodeDataType.Alignment
        );
      }
    }
  }
  // Sets the color of a module and marks it as a function module.
  // Only used by the constructor. Coordinates must be in bounds.
  setFunctionModule(x, y, isDark, type = QrCodeDataType.Function) {
    this.modules[y][x] = isDark;
    this.types[y][x] = type;
  }
  /* -- Private helper methods for constructor: Codewords and masking -- */
  // Returns a new byte string representing the given data with the appropriate error correction
  // codewords appended to it, based on this object's version and error correction level.
  addEccAndInterleave(data) {
    const ver = this.version;
    const ecl = this.ecc;
    if (data.length !== getNumDataCodewords(ver, ecl))
      throw new RangeError("Invalid argument");
    const numBlocks = NUM_ERROR_CORRECTION_BLOCKS[ecl[0]][ver];
    const blockEccLen = ECC_CODEWORDS_PER_BLOCK[ecl[0]][ver];
    const rawCodewords = Math.floor(getNumRawDataModules(ver) / 8);
    const numShortBlocks = numBlocks - rawCodewords % numBlocks;
    const shortBlockLen = Math.floor(rawCodewords / numBlocks);
    const blocks = [];
    const rsDiv = reedSolomonComputeDivisor(blockEccLen);
    for (let i = 0, k = 0; i < numBlocks; i++) {
      const dat = data.slice(k, k + shortBlockLen - blockEccLen + (i < numShortBlocks ? 0 : 1));
      k += dat.length;
      const ecc = reedSolomonComputeRemainder(dat, rsDiv);
      if (i < numShortBlocks)
        dat.push(0);
      blocks.push(dat.concat(ecc));
    }
    const result = [];
    for (let i = 0; i < blocks[0].length; i++) {
      blocks.forEach((block, j) => {
        if (i !== shortBlockLen - blockEccLen || j >= numShortBlocks)
          result.push(block[i]);
      });
    }
    return result;
  }
  // Draws the given sequence of 8-bit codewords (data and error correction) onto the entire
  // data area of this QR Code. Function modules need to be marked off before this is called.
  drawCodewords(data) {
    if (data.length !== Math.floor(getNumRawDataModules(this.version) / 8))
      throw new RangeError("Invalid argument");
    let i = 0;
    for (let right = this.size - 1; right >= 1; right -= 2) {
      if (right === 6)
        right = 5;
      for (let vert = 0; vert < this.size; vert++) {
        for (let j = 0; j < 2; j++) {
          const x = right - j;
          const upward = (right + 1 & 2) === 0;
          const y = upward ? this.size - 1 - vert : vert;
          if (!this.types[y][x] && i < data.length * 8) {
            this.modules[y][x] = getBit(data[i >>> 3], 7 - (i & 7));
            i++;
          }
        }
      }
    }
  }
  // XORs the codeword modules in this QR Code with the given mask pattern.
  // The function modules must be marked and the codeword bits must be drawn
  // before masking. Due to the arithmetic of XOR, calling applyMask() with
  // the same mask value a second time will undo the mask. A final well-formed
  // QR Code needs exactly one (not zero, two, etc.) mask applied.
  applyMask(mask) {
    if (mask < 0 || mask > 7)
      throw new RangeError("Mask value out of range");
    for (let y = 0; y < this.size; y++) {
      for (let x = 0; x < this.size; x++) {
        let invert;
        switch (mask) {
          case 0:
            invert = (x + y) % 2 === 0;
            break;
          case 1:
            invert = y % 2 === 0;
            break;
          case 2:
            invert = x % 3 === 0;
            break;
          case 3:
            invert = (x + y) % 3 === 0;
            break;
          case 4:
            invert = (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0;
            break;
          case 5:
            invert = x * y % 2 + x * y % 3 === 0;
            break;
          case 6:
            invert = (x * y % 2 + x * y % 3) % 2 === 0;
            break;
          case 7:
            invert = ((x + y) % 2 + x * y % 3) % 2 === 0;
            break;
          default:
            throw new Error("Unreachable");
        }
        if (!this.types[y][x] && invert)
          this.modules[y][x] = !this.modules[y][x];
      }
    }
  }
  // Calculates and returns the penalty score based on state of this QR Code's current modules.
  // This is used by the automatic mask choice algorithm to find the mask pattern that yields the lowest score.
  getPenaltyScore() {
    let result = 0;
    for (let y = 0; y < this.size; y++) {
      let runColor = false;
      let runX = 0;
      const runHistory = [0, 0, 0, 0, 0, 0, 0];
      for (let x = 0; x < this.size; x++) {
        if (this.modules[y][x] === runColor) {
          runX++;
          if (runX === 5)
            result += PENALTY_N1;
          else if (runX > 5)
            result++;
        } else {
          this.finderPenaltyAddHistory(runX, runHistory);
          if (!runColor)
            result += this.finderPenaltyCountPatterns(runHistory) * PENALTY_N3;
          runColor = this.modules[y][x];
          runX = 1;
        }
      }
      result += this.finderPenaltyTerminateAndCount(runColor, runX, runHistory) * PENALTY_N3;
    }
    for (let x = 0; x < this.size; x++) {
      let runColor = false;
      let runY = 0;
      const runHistory = [0, 0, 0, 0, 0, 0, 0];
      for (let y = 0; y < this.size; y++) {
        if (this.modules[y][x] === runColor) {
          runY++;
          if (runY === 5)
            result += PENALTY_N1;
          else if (runY > 5)
            result++;
        } else {
          this.finderPenaltyAddHistory(runY, runHistory);
          if (!runColor)
            result += this.finderPenaltyCountPatterns(runHistory) * PENALTY_N3;
          runColor = this.modules[y][x];
          runY = 1;
        }
      }
      result += this.finderPenaltyTerminateAndCount(runColor, runY, runHistory) * PENALTY_N3;
    }
    for (let y = 0; y < this.size - 1; y++) {
      for (let x = 0; x < this.size - 1; x++) {
        const color = this.modules[y][x];
        if (color === this.modules[y][x + 1] && color === this.modules[y + 1][x] && color === this.modules[y + 1][x + 1]) {
          result += PENALTY_N2;
        }
      }
    }
    let dark = 0;
    for (const row of this.modules)
      dark = row.reduce((sum, color) => sum + (color ? 1 : 0), dark);
    const total = this.size * this.size;
    const k = Math.ceil(Math.abs(dark * 20 - total * 10) / total) - 1;
    result += k * PENALTY_N4;
    return result;
  }
  /* -- Private helper functions -- */
  // Returns an ascending list of positions of alignment patterns for this version number.
  // Each position is in the range [0,177), and are used on both the x and y axes.
  // This could be implemented as lookup table of 40 variable-length lists of integers.
  getAlignmentPatternPositions() {
    if (this.version === 1) {
      return [];
    } else {
      const numAlign = Math.floor(this.version / 7) + 2;
      const step = this.version === 32 ? 26 : Math.ceil((this.version * 4 + 4) / (numAlign * 2 - 2)) * 2;
      const result = [6];
      for (let pos = this.size - 7; result.length < numAlign; pos -= step)
        result.splice(1, 0, pos);
      return result;
    }
  }
  // Can only be called immediately after a light run is added, and
  // returns either 0, 1, or 2. A helper function for getPenaltyScore().
  finderPenaltyCountPatterns(runHistory) {
    const n = runHistory[1];
    const core = n > 0 && runHistory[2] === n && runHistory[3] === n * 3 && runHistory[4] === n && runHistory[5] === n;
    return (core && runHistory[0] >= n * 4 && runHistory[6] >= n ? 1 : 0) + (core && runHistory[6] >= n * 4 && runHistory[0] >= n ? 1 : 0);
  }
  // Must be called at the end of a line (row or column) of modules. A helper function for getPenaltyScore().
  finderPenaltyTerminateAndCount(currentRunColor, currentRunLength, runHistory) {
    if (currentRunColor) {
      this.finderPenaltyAddHistory(currentRunLength, runHistory);
      currentRunLength = 0;
    }
    currentRunLength += this.size;
    this.finderPenaltyAddHistory(currentRunLength, runHistory);
    return this.finderPenaltyCountPatterns(runHistory);
  }
  // Pushes the given value to the front and drops the last value. A helper function for getPenaltyScore().
  finderPenaltyAddHistory(currentRunLength, runHistory) {
    if (runHistory[0] === 0)
      currentRunLength += this.size;
    runHistory.pop();
    runHistory.unshift(currentRunLength);
  }
};
function appendBits(val, len, bb) {
  if (len < 0 || len > 31 || val >>> len !== 0)
    throw new RangeError("Value out of range");
  for (let i = len - 1; i >= 0; i--)
    bb.push(val >>> i & 1);
}
function getBit(x, i) {
  return (x >>> i & 1) !== 0;
}
var QrSegment = class {
  // Creates a new QR Code segment with the given attributes and data.
  // The character count (numChars) must agree with the mode and the bit buffer length,
  // but the constraint isn't checked. The given bit buffer is cloned and stored.
  constructor(mode, numChars, bitData) {
    this.mode = mode;
    this.numChars = numChars;
    this.bitData = bitData;
    if (numChars < 0)
      throw new RangeError("Invalid argument");
    this.bitData = bitData.slice();
  }
  /* -- Methods -- */
  // Returns a new copy of the data bits of this segment.
  getData() {
    return this.bitData.slice();
  }
};
var MODE_NUMERIC = [1, 10, 12, 14];
var MODE_ALPHANUMERIC = [2, 9, 11, 13];
var MODE_BYTE = [4, 8, 16, 16];
function numCharCountBits(mode, ver) {
  return mode[Math.floor((ver + 7) / 17) + 1];
}
function makeBytes(data) {
  const bb = [];
  for (const b of data)
    appendBits(b, 8, bb);
  return new QrSegment(MODE_BYTE, data.length, bb);
}
function makeNumeric(digits) {
  if (!isNumeric(digits))
    throw new RangeError("String contains non-numeric characters");
  const bb = [];
  for (let i = 0; i < digits.length; ) {
    const n = Math.min(digits.length - i, 3);
    appendBits(Number.parseInt(digits.substring(i, i + n), 10), n * 3 + 1, bb);
    i += n;
  }
  return new QrSegment(MODE_NUMERIC, digits.length, bb);
}
function makeAlphanumeric(text) {
  if (!isAlphanumeric(text))
    throw new RangeError("String contains unencodable characters in alphanumeric mode");
  const bb = [];
  let i;
  for (i = 0; i + 2 <= text.length; i += 2) {
    let temp = ALPHANUMERIC_CHARSET.indexOf(text.charAt(i)) * 45;
    temp += ALPHANUMERIC_CHARSET.indexOf(text.charAt(i + 1));
    appendBits(temp, 11, bb);
  }
  if (i < text.length)
    appendBits(ALPHANUMERIC_CHARSET.indexOf(text.charAt(i)), 6, bb);
  return new QrSegment(MODE_ALPHANUMERIC, text.length, bb);
}
function makeSegments(text) {
  if (text === "")
    return [];
  else if (isNumeric(text))
    return [makeNumeric(text)];
  else if (isAlphanumeric(text))
    return [makeAlphanumeric(text)];
  else
    return [makeBytes(toUtf8ByteArray(text))];
}
function isNumeric(text) {
  return NUMERIC_REGEX.test(text);
}
function isAlphanumeric(text) {
  return ALPHANUMERIC_REGEX.test(text);
}
function getTotalBits(segs, version) {
  let result = 0;
  for (const seg of segs) {
    const ccbits = numCharCountBits(seg.mode, version);
    if (seg.numChars >= 1 << ccbits)
      return Number.POSITIVE_INFINITY;
    result += 4 + ccbits + seg.bitData.length;
  }
  return result;
}
function toUtf8ByteArray(str) {
  str = encodeURI(str);
  const result = [];
  for (let i = 0; i < str.length; i++) {
    if (str.charAt(i) !== "%") {
      result.push(str.charCodeAt(i));
    } else {
      result.push(Number.parseInt(str.substring(i + 1, i + 3), 16));
      i += 2;
    }
  }
  return result;
}
function getNumRawDataModules(ver) {
  if (ver < MIN_VERSION || ver > MAX_VERSION)
    throw new RangeError("Version number out of range");
  let result = (16 * ver + 128) * ver + 64;
  if (ver >= 2) {
    const numAlign = Math.floor(ver / 7) + 2;
    result -= (25 * numAlign - 10) * numAlign - 55;
    if (ver >= 7)
      result -= 36;
  }
  return result;
}
function getNumDataCodewords(ver, ecl) {
  return Math.floor(getNumRawDataModules(ver) / 8) - ECC_CODEWORDS_PER_BLOCK[ecl[0]][ver] * NUM_ERROR_CORRECTION_BLOCKS[ecl[0]][ver];
}
function reedSolomonComputeDivisor(degree) {
  if (degree < 1 || degree > 255)
    throw new RangeError("Degree out of range");
  const result = [];
  for (let i = 0; i < degree - 1; i++)
    result.push(0);
  result.push(1);
  let root = 1;
  for (let i = 0; i < degree; i++) {
    for (let j = 0; j < result.length; j++) {
      result[j] = reedSolomonMultiply(result[j], root);
      if (j + 1 < result.length)
        result[j] ^= result[j + 1];
    }
    root = reedSolomonMultiply(root, 2);
  }
  return result;
}
function reedSolomonComputeRemainder(data, divisor) {
  const result = divisor.map((_) => 0);
  for (const b of data) {
    const factor = b ^ result.shift();
    result.push(0);
    divisor.forEach((coef, i) => result[i] ^= reedSolomonMultiply(coef, factor));
  }
  return result;
}
function reedSolomonMultiply(x, y) {
  if (x >>> 8 !== 0 || y >>> 8 !== 0)
    throw new RangeError("Byte out of range");
  let z = 0;
  for (let i = 7; i >= 0; i--) {
    z = z << 1 ^ (z >>> 7) * 285;
    z ^= (y >>> i & 1) * x;
  }
  return z;
}
function encodeSegments(segs, ecl, minVersion = 1, maxVersion = 40, mask = -1, boostEcl = true) {
  if (!(MIN_VERSION <= minVersion && minVersion <= maxVersion && maxVersion <= MAX_VERSION) || mask < -1 || mask > 7) {
    throw new RangeError("Invalid value");
  }
  let version;
  let dataUsedBits;
  for (version = minVersion; ; version++) {
    const dataCapacityBits2 = getNumDataCodewords(version, ecl) * 8;
    const usedBits = getTotalBits(segs, version);
    if (usedBits <= dataCapacityBits2) {
      dataUsedBits = usedBits;
      break;
    }
    if (version >= maxVersion)
      throw new RangeError("Data too long");
  }
  for (const newEcl of [MEDIUM, QUARTILE, HIGH]) {
    if (boostEcl && dataUsedBits <= getNumDataCodewords(version, newEcl) * 8)
      ecl = newEcl;
  }
  const bb = [];
  for (const seg of segs) {
    appendBits(seg.mode[0], 4, bb);
    appendBits(seg.numChars, numCharCountBits(seg.mode, version), bb);
    for (const b of seg.getData())
      bb.push(b);
  }
  const dataCapacityBits = getNumDataCodewords(version, ecl) * 8;
  appendBits(0, Math.min(4, dataCapacityBits - bb.length), bb);
  appendBits(0, (8 - bb.length % 8) % 8, bb);
  for (let padByte = 236; bb.length < dataCapacityBits; padByte ^= 236 ^ 17)
    appendBits(padByte, 8, bb);
  const dataCodewords = Array.from({ length: Math.ceil(bb.length / 8) }, () => 0);
  bb.forEach((b, i) => dataCodewords[i >>> 3] |= b << 7 - (i & 7));
  return new QrCode(version, ecl, dataCodewords, mask);
}
function encode(data, options) {
  const {
    ecc = "L",
    boostEcc = false,
    minVersion = 1,
    maxVersion = 40,
    maskPattern = -1,
    border = 1
  } = options || {};
  const segment = typeof data === "string" ? makeSegments(data) : Array.isArray(data) ? [makeBytes(data)] : void 0;
  if (!segment)
    throw new Error(`uqr only supports encoding string and binary data, but got: ${typeof data}`);
  const qr = encodeSegments(
    segment,
    EccMap[ecc],
    minVersion,
    maxVersion,
    maskPattern,
    boostEcc
  );
  const result = addBorder({
    version: qr.version,
    maskPattern: qr.mask,
    size: qr.size,
    data: qr.modules,
    types: qr.types
  }, border);
  if (options?.invert)
    result.data = result.data.map((row) => row.map((mod) => !mod));
  options?.onEncoded?.(result);
  return result;
}
function addBorder(input, border = 1) {
  if (!border)
    return input;
  const { size } = input;
  const newSize = size + border * 2;
  input.size = newSize;
  input.data.forEach((row) => {
    for (let i = 0; i < border; i++) {
      row.unshift(false);
      row.push(false);
    }
  });
  for (let i = 0; i < border; i++) {
    input.data.unshift(Array.from({ length: newSize }, (_) => false));
    input.data.push(Array.from({ length: newSize }, (_) => false));
  }
  const b = QrCodeDataType.Border;
  input.types.forEach((row) => {
    for (let i = 0; i < border; i++) {
      row.unshift(b);
      row.push(b);
    }
  });
  for (let i = 0; i < border; i++) {
    input.types.unshift(Array.from({ length: newSize }, (_) => b));
    input.types.push(Array.from({ length: newSize }, (_) => b));
  }
  return input;
}
function escapeAttr(value) {
  return value.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
function renderSVG(data, options = {}) {
  const result = encode(data, options);
  const {
    pixelSize = 10,
    whiteColor = "white",
    blackColor = "black"
  } = options;
  const height = result.size * pixelSize;
  const width = result.size * pixelSize;
  let svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${width} ${height}">`;
  const paths = [];
  for (let row = 0; row < result.size; row++) {
    for (let col = 0; col < result.size; col++) {
      const x = col * pixelSize;
      const y = row * pixelSize;
      if (result.data[row][col])
        paths.push(`M${x},${y}h${pixelSize}v${pixelSize}h-${pixelSize}z`);
    }
  }
  svg += `<rect fill="${escapeAttr(whiteColor)}" width="${width}" height="${height}"/>`;
  svg += `<path fill="${escapeAttr(blackColor)}" d="${paths.join("")}"/>`;
  svg += "</svg>";
  return svg;
}

// src.js
var SCOPES = "offline read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement";
var TOOLS = [
  {
    name: "whoop_sync",
    title: "Read WHOOP",
    description: "Reads the owner's WHOOP recovery, strain, sleep and workouts for the last few days. Days are local calendar days. Times in minutes, energy in kcal.",
    inputSchema: { type: "object", properties: { days: { type: "integer", minimum: 1, maximum: 90, description: "How many days back to read. Default 7." } }, additionalProperties: false },
    annotations: { title: "Read WHOOP", readOnlyHint: true, destructiveHint: false, openWorldHint: false }
  },
  {
    name: "planner_pull",
    title: "Get planner changes",
    description: "Returns items of the owner's 2027 planner (tasks, habits, money, notes and so on) that changed after a point. Start with since 0, and pass the returned seq next time.",
    inputSchema: { type: "object", properties: { since: { type: "integer", minimum: 0 } }, additionalProperties: false },
    annotations: { title: "Get planner changes", readOnlyHint: true, destructiveHint: false, openWorldHint: false }
  },
  {
    name: "planner_push",
    title: "Save planner changes",
    description: "Saves items of the owner's 2027 planner. The newest version of an item wins, and replaced versions are kept for 30 days.",
    inputSchema: { type: "object", properties: { items: { type: "array", maxItems: 200, items: { type: "array", description: "[kind, item]. An item has an id, a time u in milliseconds, and x: 1 when deleted." } } }, required: ["items"], additionalProperties: false },
    annotations: { title: "Save planner changes", readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false }
  }
];
var CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "content-type", "Access-Control-Allow-Methods": "POST", "Access-Control-Max-Age": "86400" };
var src_default = {
  async fetch(req, env) {
    const url = new URL(req.url), path = url.pathname, GET = req.method === "GET";
    try {
      if (!env.DB) return page("Almost there", "<p>This Worker has no database yet. In Cloudflare, open its Bindings, add a D1 database and name the binding <b>DB</b>. Then reload this page.</p>");
      if (path === "/" && GET) return home(req, url, env);
      if (path === "/login" && GET) return login(url, env);
      if (path === "/callback" && GET) return callback(req, url, env);
      if (req.method === "POST" && ["/claim", "/keys"].includes(path)) {
        if (req.headers.get("Origin") !== url.origin) return new Response("Not allowed", { status: 403 });
        return path === "/claim" ? claim(url, env) : keys(req, url, env);
      }
      const m = path.match(/^\/(c|o)\/([a-f0-9]{48})(\/mcp|\/api)?$/);
      if (m && same(m[2], await get(env, "key"))) {
        if (m[1] === "o" && !m[3] && GET) return open(url, env, m[2]);
        if (m[1] === "c" && m[3] === "/mcp") return mcp(req, env);
        if (m[1] === "c" && m[3] === "/api") return direct(req, env);
      }
      return new Response("Not found", { status: 404 });
    } catch (e) {
      return page("Something went wrong", `<p>${esc(e.message === "reconnect" ? "WHOOP signed this link out." : e.message)}</p><p><a class="b" href="/">Back</a></p>`, 500);
    }
  }
};
var ready;
var table = (env) => ready ||= env.DB.batch(["CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)", "CREATE TABLE IF NOT EXISTS items (k TEXT, id TEXT, u INTEGER, j TEXT, s INTEGER, PRIMARY KEY (k, id))", "CREATE UNIQUE INDEX IF NOT EXISTS items_s ON items (s)", "CREATE TABLE IF NOT EXISTS old (k TEXT, id TEXT, u INTEGER, j TEXT, at INTEGER)"].map((q) => env.DB.prepare(q))).catch((e) => {
  ready = null;
  throw e;
});
async function get(env, k) {
  await table(env);
  return (await env.DB.prepare("SELECT v FROM kv WHERE k = ?").bind(k).first())?.v ?? null;
}
async function put(env, o) {
  await table(env);
  await env.DB.batch(Object.entries(o).map(([k, v]) => env.DB.prepare("INSERT INTO kv (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v").bind(k, String(v))));
}
async function pull(env, since) {
  await table(env);
  since = Math.max(0, Math.floor(+since || 0));
  const { results } = await env.DB.prepare("SELECT k, j, s FROM items WHERE s > ? ORDER BY s LIMIT 301").bind(since).all();
  const items = [];
  let size = 0, seq = since, more = results.length > 300;
  for (const r of results.slice(0, 300)) {
    if (items.length && size + r.j.length > 18e4) {
      more = true;
      break;
    }
    items.push([r.k, JSON.parse(r.j)]);
    size += r.j.length;
    seq = r.s;
  }
  return { v: 1, seq, more, items };
}
async function push(env, items) {
  await table(env);
  if (!Array.isArray(items) || items.length > 200) throw new Error("Send up to 200 items at a time.");
  const now = Date.now(), q = [], bad = [];
  for (const x of items) {
    const [k, it] = Array.isArray(x) ? x : [], j = it && typeof it === "object" ? JSON.stringify(it) : "";
    if (!/^[a-z]{2,12}$/.test(k || "") || typeof it?.id !== "string" || !it.id || it.id.length > 100 || !Number.isFinite(it.u) || it.u > now + 864e5 || j.length > 15e5) {
      bad.push(it?.id ?? null);
      continue;
    }
    const u = Math.floor(it.u);
    q.push(env.DB.prepare("INSERT INTO old (k, id, u, j, at) SELECT k, id, u, j, ? FROM items WHERE k = ? AND id = ? AND u < ? AND k NOT IN ('whoop', 'wlog')").bind(now, k, it.id, before(u, j.length)));
    q.push(env.DB.prepare("INSERT INTO items (k, id, u, j, s) VALUES (?, ?, ?, ?, (SELECT COALESCE(MAX(s), 0) + 1 FROM items)) ON CONFLICT (k, id) DO UPDATE SET u = excluded.u, j = excluded.j, s = excluded.s WHERE excluded.u > items.u").bind(k, it.id, u, j));
  }
  if (q.length) {
    q.push(env.DB.prepare("DELETE FROM old WHERE at < ?").bind(now - 30 * 864e5));
    await env.DB.batch(q);
  }
  return { v: 1, saved: items.length - bad.length, bad };
}
var before = (u, size) => u - (size > 2e4 ? 6e5 : 0);
var run = (env, name, a = {}) => name === "whoop_sync" ? sync(env, a.days) : name === "planner_pull" ? pull(env, a.since) : push(env, a.items);
var say = (e) => e.message === "reconnect" ? "WHOOP signed this link out. Open the link's home page and connect WHOOP again." : e.message === "nowhoop" ? "WHOOP isn't connected to this link yet. Open the link's home page to connect it." : e.message;
async function direct(req, env) {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return new Response(null, { status: 405, headers: CORS });
  const b = await req.json().catch(() => null), head = { ...CORS, "Cache-Control": "no-store" };
  if (!TOOLS.some((t) => t.name === b?.tool)) return Response.json({ error: "Not supported" }, { status: 400, headers: head });
  try {
    return Response.json(await run(env, b.tool, b.args), { headers: head });
  } catch (e) {
    return Response.json({ error: say(e) }, { status: 502, headers: head });
  }
}
var base = (env) => env.WHOOP_API || "https://api.prod.whoop.com";
var rand = (n) => [...crypto.getRandomValues(new Uint8Array(n))].map((b) => b.toString(16).padStart(2, "0")).join("");
var same = (a, b) => {
  if (!a || !b || a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
};
var cookie = (req, n) => (req.headers.get("Cookie") || "").match(new RegExp("(?:^|;\\s*)" + n + "=([a-f0-9]+)"))?.[1];
var own = (t) => `own=${t}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=31536000`;
var go = (to, set) => new Response(null, { status: 303, headers: { Location: to, "Cache-Control": "no-store", ...set ? { "Set-Cookie": set } : {} } });
async function creds(env) {
  return { id: (env.WHOOP_ID || await get(env, "wid") || "").trim(), secret: (env.WHOOP_SECRET || await get(env, "wsec") || "").trim() };
}
var COPY = `onclick="navigator.clipboard.writeText(this.previousElementSibling.textContent);this.textContent='Copied'"`;
async function home(req, url, env) {
  const key = await get(env, "key");
  if (!key) return page("Your planner link", '<p>This private link joins your planner on the web and your iPad, and brings in WHOOP. Set it up once, and only you can open it.</p><form method="post" action="/claim"><button class="b">Make it mine</button></form>');
  if (!same(cookie(req, "own"), await get(env, "own"))) return page("This link is taken", `<p>Open it in the browser you set it up with.</p>${await get(env, "owner") ? `<p>Or prove it's you:</p><p><a class="b" href="/login">Sign in with WHOOP</a></p>` : ""}`, 403);
  const c = await creds(env), on = await get(env, "refresh") && !await get(env, "dead"), n = (await env.DB.prepare("SELECT COUNT(*) n FROM items").first()).n;
  return page("Your planner link", `<p>Anyone who has the private address below can read and change your planner, so don't share it.</p>
<h2>Web planner</h2><ol><li>In Claude, open Customize, then Connectors, and choose Add custom connector.</li><li>Name it exactly <b>WHOOP</b> and paste this address. No sign-in is needed.</li></ol><code>${url.origin}/c/${key}/mcp</code><button class="b s" ${COPY}>Copy</button>
<h2>iPad app</h2><p>Point the iPad's camera at this code, then tap the link.</p><div class="q">${renderSVG(url.origin + "/o/" + key, { border: 2 })}</div>
<h2>WHOOP</h2>${on ? '<p class="ok">Connected</p>' : !c.id || !c.secret ? `<ol><li>Open your app at <a href="https://developer-dashboard.whoop.com" target="_blank" rel="noopener">developer-dashboard.whoop.com</a> and add this Redirect URL:</li></ol><code>${url.origin}/callback</code><button class="b s" ${COPY}>Copy</button><form method="post" action="/keys"><label>Client ID<input name="id" required autocomplete="off" maxlength="200"></label><label>Client Secret<input name="secret" type="password" required autocomplete="off" maxlength="300"></label><button class="b">Save and connect</button></form>` : `<p>Check that your WHOOP app has this Redirect URL: <b>${url.origin}/callback</b></p><p><a class="b" href="/login">Connect WHOOP</a></p>${env.WHOOP_ID ? "" : '<form method="post" action="/keys"><input type="hidden" name="clear" value="1"><button class="t">Change the WHOOP keys</button></form>'}`}
<p class="m">${n} planner item${n === 1 ? "" : "s"} stored here.</p>`);
}
async function claim(url, env) {
  await table(env);
  const key = rand(24), t = rand(24), r = await env.DB.prepare("INSERT OR IGNORE INTO kv (k, v) VALUES ('key', ?)").bind(key).run();
  if (!r.meta.changes) return go("/");
  await put(env, { own: t });
  return go("/", own(t));
}
async function keys(req, url, env) {
  if (!same(cookie(req, "own"), await get(env, "own"))) return page("This link is taken", "", 403);
  const f = await req.formData();
  if (f.get("clear")) {
    await put(env, { wid: "", wsec: "" });
    return go("/");
  }
  await put(env, { wid: String(f.get("id") || "").trim().slice(0, 200), wsec: String(f.get("secret") || "").trim().slice(0, 300) });
  return go("/login");
}
async function open(url, env, key) {
  const app = "planner27://link?u=" + encodeURIComponent(`${url.origin}/c/${key}`), r = page("Connect this iPad", `<p>Tap the button to connect the Planner app on this iPad.</p><p><a class="b" href="${app}">Open the Planner app</a></p><p class="m">Install the app first if nothing happens.</p>`);
  r.headers.append("Set-Cookie", own(await get(env, "own")));
  return r;
}
async function login(url, env) {
  const c = await creds(env);
  if (!c.id || !c.secret) return go("/");
  const state = rand(8), to = new URL(base(env) + "/oauth/oauth2/auth");
  to.search = new URLSearchParams({ response_type: "code", client_id: c.id, redirect_uri: url.origin + "/callback", scope: SCOPES, state });
  return new Response(null, { status: 302, headers: { Location: to.href, "Set-Cookie": `s=${state}; Path=/callback; HttpOnly; Secure; SameSite=Lax; Max-Age=900`, "Cache-Control": "no-store" } });
}
async function callback(req, url, env) {
  const q = url.searchParams;
  if (q.get("error")) return page("WHOOP said no", `<p>${esc(q.get("error_description") || q.get("error"))}</p><p><a class="b" href="/login">Try again</a></p>`, 400);
  if (!same(cookie(req, "s"), q.get("state"))) return page("That sign-in expired", '<p><a class="b" href="/login">Try again</a></p>', 400);
  const t = await token(env, { grant_type: "authorization_code", code: q.get("code") || "", redirect_uri: url.origin + "/callback" });
  const me = await (await fetch(base(env) + "/developer/v2/user/profile/basic", { headers: { Authorization: "Bearer " + t.access_token } })).json(), id = String(me.user_id || ""), owner = await get(env, "owner"), mine = same(cookie(req, "own"), await get(env, "own"));
  if (!id) throw new Error("WHOOP did not say whose account this is. Try again.");
  if (!mine && owner !== id) return page("This link belongs to someone else", "<p>Only its owner can open it.</p>", 403);
  if (!t.refresh_token) throw new Error("WHOOP did not allow lasting access. Try again.");
  await put(env, { owner: id, access: t.access_token, refresh: t.refresh_token, expiry: Date.now() + (t.expires_in || 3600) * 1e3, dead: "" });
  return go("/", own(await get(env, "own")));
}
async function token(env, p) {
  const c = await creds(env);
  const r = await fetch(base(env) + "/oauth/oauth2/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ ...p, client_id: c.id, client_secret: c.secret }) });
  if (!r.ok) {
    const e = new Error(r.status === 400 || r.status === 401 ? "WHOOP refused the sign-in. Check the Client ID, the Client Secret and the Redirect URL." : "WHOOP is not answering right now (" + r.status + ").");
    e.status = r.status;
    throw e;
  }
  return r.json();
}
async function access(env, bad) {
  if (!await get(env, "refresh")) throw new Error("nowhoop");
  for (let i = 0; i < 20; i++) {
    const a = await get(env, "access");
    if (a && a !== bad && Date.now() < +await get(env, "expiry") - 6e4) return a;
    if (await get(env, "dead")) throw new Error("reconnect");
    await env.DB.prepare("INSERT OR IGNORE INTO kv (k, v) VALUES ('lock', '0')").run();
    const now = Date.now(), won = await env.DB.prepare("UPDATE kv SET v = ? WHERE k = 'lock' AND CAST(v AS INTEGER) < ?").bind(String(now + 2e4), now).run();
    if (won.meta.changes) {
      try {
        const b = await get(env, "access");
        if (b !== a) return b;
        const t = await token(env, { grant_type: "refresh_token", refresh_token: await get(env, "refresh"), scope: "offline" });
        await put(env, { access: t.access_token, refresh: t.refresh_token || await get(env, "refresh"), expiry: Date.now() + (t.expires_in || 3600) * 1e3 });
        return t.access_token;
      } catch (e) {
        if (e.status === 400 || e.status === 401) {
          await put(env, { dead: "1" });
          throw new Error("reconnect");
        }
        throw e;
      } finally {
        await put(env, { lock: 0 });
      }
    }
    await new Promise((r) => setTimeout(r, 400));
  }
  throw new Error("WHOOP is busy. Try again in a minute.");
}
async function api(env, path) {
  let bad;
  for (let i = 0; i < 2; i++) {
    const a = await access(env, bad), r = await fetch(base(env) + "/developer" + path, { headers: { Authorization: "Bearer " + a } });
    if (r.status === 401 && !i) {
      bad = a;
      continue;
    }
    if (r.status === 429) throw new Error("WHOOP is limiting requests. Try again in a minute.");
    if (!r.ok) throw new Error("WHOOP error " + r.status);
    return r.json();
  }
}
async function all(env, path, start) {
  const out = [];
  let next = "";
  for (let i = 0; i < 6; i++) {
    const j = await api(env, `${path}?limit=25&start=${encodeURIComponent(start)}${next ? "&nextToken=" + encodeURIComponent(next) : ""}`);
    out.push(...j.records || []);
    next = j.next_token;
    if (!next) break;
  }
  return out;
}
var local = (t, off) => {
  const m = /^([+-])(\d\d):?(\d\d)$/.exec(off || "");
  return new Date(Date.parse(t) + (m ? (m[1] === "-" ? -1 : 1) * (+m[2] * 60 + +m[3]) * 6e4 : 0)).toISOString();
};
var r1 = (x, n = 0) => x == null ? void 0 : Math.round(x * 10 ** n) / 10 ** n;
var mn = (x) => x == null ? void 0 : Math.round(x / 6e4);
async function sync(env, days) {
  days = Math.max(1, Math.min(90, Math.floor(+days || 7)));
  const start = new Date(Date.now() - (days + 1) * 864e5).toISOString();
  await access(env);
  const [rec, cyc, slp, wo] = await Promise.all(["/v2/recovery", "/v2/cycle", "/v2/activity/sleep", "/v2/activity/workout"].map((p) => all(env, p, start)));
  const D = {}, at = (d) => D[d] ||= { d }, cd = {}, sl = new Map(slp.map((s) => [s.id, s])), rc = new Map(rec.map((r) => [r.cycle_id, r]));
  for (const c of cyc) {
    const s = sl.get(rc.get(c.id)?.sleep_id);
    cd[c.id] = s ? local(s.end, s.timezone_offset).slice(0, 10) : local(new Date(Date.parse(c.start) + 6 * 36e5).toISOString(), c.timezone_offset).slice(0, 10);
  }
  for (const s of slp) {
    if (s.nap) {
      const o2 = at(local(s.start, s.timezone_offset).slice(0, 10));
      o2.nap = (o2.nap || 0) + mn(Date.parse(s.end) - Date.parse(s.start));
      continue;
    }
    const o = at(local(s.end, s.timezone_offset).slice(0, 10)), z = s.score?.stage_summary, n = s.score?.sleep_needed;
    const t = z ? z.total_light_sleep_time_milli + z.total_slow_wave_sleep_time_milli + z.total_rem_sleep_time_milli : null;
    if (o.sl && mn(t) < o.sl) continue;
    Object.assign(o, { on: local(s.start, s.timezone_offset).slice(0, 16), off: local(s.end, s.timezone_offset).slice(0, 16) });
    if (z) Object.assign(o, { sl: mn(t), light: mn(z.total_light_sleep_time_milli), deep: mn(z.total_slow_wave_sleep_time_milli), rem: mn(z.total_rem_sleep_time_milli), awake: mn(z.total_awake_time_milli), inb: mn(z.total_in_bed_time_milli), cyc: r1(z.sleep_cycle_count), dist: r1(z.disturbance_count) });
    if (n) Object.assign(o, { need: mn((n.baseline_milli || 0) + (n.need_from_sleep_debt_milli || 0) + (n.need_from_recent_strain_milli || 0) + (n.need_from_recent_nap_milli || 0)), debt: mn(n.need_from_sleep_debt_milli), base: mn(n.baseline_milli), nst: mn(n.need_from_recent_strain_milli), nnap: mn(n.need_from_recent_nap_milli) });
    Object.assign(o, { perf: r1(s.score?.sleep_performance_percentage), eff: r1(s.score?.sleep_efficiency_percentage), cons: r1(s.score?.sleep_consistency_percentage), resp: r1(s.score?.respiratory_rate, 1) });
  }
  for (const r of rec) {
    const d = cd[r.cycle_id], s = r.score;
    if (d && s) Object.assign(at(d), { rec: r1(s.recovery_score), rhr: r1(s.resting_heart_rate), hrv: r1(s.hrv_rmssd_milli), spo2: r1(s.spo2_percentage, 1), skin: r1(s.skin_temp_celsius, 1) });
  }
  for (const c of cyc) {
    const s = c.score;
    if (s) Object.assign(at(cd[c.id]), { st: r1(s.strain, 1), kcal: r1(s.kilojoule / 4.184), avg: r1(s.average_heart_rate), max: r1(s.max_heart_rate) });
  }
  const workouts = wo.map((w) => {
    const s = w.score || {}, z = s.zone_durations || {}, a = local(w.start, w.timezone_offset);
    return { id: String(w.id), d: a.slice(0, 10), at: a.slice(11, 16), n: (w.sport_name || "Workout").replace(/[-_]/g, " ").replace(/^\w/, (c) => c.toUpperCase()), min: mn(Date.parse(w.end) - Date.parse(w.start)), st: r1(s.strain, 1), avg: r1(s.average_heart_rate), max: r1(s.max_heart_rate), kcal: s.kilojoule == null ? void 0 : r1(s.kilojoule / 4.184), z: ["one", "two", "three", "four", "five"].map((k) => mn(z[`zone_${k}_milli`]) || 0) };
  });
  return { v: 1, at: (/* @__PURE__ */ new Date()).toISOString(), days: Object.values(D).sort((a, b) => a.d < b.d ? -1 : 1), workouts };
}
async function mcp(req, env) {
  if (req.method !== "POST") return new Response(null, { status: 405, headers: { Allow: "POST" } });
  let b;
  try {
    b = await req.json();
  } catch {
    return Response.json({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } }, { status: 400 });
  }
  const list = Array.isArray(b) ? b : [b], out = (await Promise.all(list.map((m) => answer(m, env)))).filter(Boolean);
  if (!out.length) return new Response(null, { status: 202 });
  return Response.json(Array.isArray(b) ? out : out[0], { headers: { "Cache-Control": "no-store" } });
}
async function answer(m, env) {
  if (m?.id === void 0 || m.id === null) return null;
  const ok = (result) => ({ jsonrpc: "2.0", id: m.id, result });
  if (m.method === "initialize") return ok({ protocolVersion: ["2025-06-18", "2025-03-26", "2024-11-05"].includes(m.params?.protocolVersion) ? m.params.protocolVersion : "2025-06-18", capabilities: { tools: {} }, serverInfo: { name: "planner-link", title: "WHOOP", version: "2.0.0" } });
  if (m.method === "ping") return ok({});
  if (m.method === "tools/list") return ok({ tools: TOOLS });
  if (m.method === "tools/call" && TOOLS.some((t) => t.name === m.params?.name)) {
    try {
      return ok({ content: [{ type: "text", text: JSON.stringify(await run(env, m.params.name, m.params.arguments)) }] });
    } catch (e) {
      return ok({ isError: true, content: [{ type: "text", text: say(e) }] });
    }
  }
  return { jsonrpc: "2.0", id: m.id, error: { code: m.method === "tools/call" ? -32602 : -32601, message: "Not supported" } };
}
var esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
function page(title, body, status = 200) {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>${title}</title><style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:#0a0c14;color:#eef1f8;font:17px/1.55 system-ui,sans-serif}main{max-width:560px;width:100%;box-sizing:border-box;padding:40px 24px}h1{font-size:36px;line-height:1.1;letter-spacing:-.03em;font-weight:600;margin:0 0 12px}h2{font-size:21px;font-weight:600;margin:36px 0 8px;padding-top:26px;border-top:1px solid #262b3b}code{display:block;padding:14px 16px;border-radius:12px;background:#1a1e2c;overflow-wrap:anywhere;font-size:15px}.b{display:inline-block;margin-top:10px;padding:13px 22px;border:0;border-radius:14px;background:#ffb067;color:#2a1404;font:600 17px system-ui;text-decoration:none;cursor:pointer}.s{padding:9px 16px;font-size:15px}.t{background:none;border:0;color:#aeb3c2;font:16px system-ui;text-decoration:underline;cursor:pointer;padding:8px 0}.q{width:230px;padding:10px;border-radius:18px;background:#fff}.q svg{display:block;width:100%}.ok{color:#7fe0a4;font-weight:600}.m{color:#aeb3c2;font-size:15px;margin-top:32px}label{display:block;margin-top:14px;color:#c9cedb;font-size:15px}input{display:block;width:100%;box-sizing:border-box;margin-top:5px;padding:12px 14px;border-radius:12px;border:1px solid #394057;background:#141826;color:#fff;font:16px system-ui}ol{padding-left:22px}li{margin:8px 0}a{color:#ffb067}</style><main><h1>${title}</h1>${body}</main></html>`, { status, headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "same-origin", "X-Frame-Options": "DENY" } });
}
export {
  src_default as default
};
