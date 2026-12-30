import { expect, test } from 'vitest';
import { rupees, toPaise } from './menu';

test('rupees shows whole and part amounts', () => {
  expect(rupees(12000)).toBe('120');
  expect(rupees(9950)).toBe('99.50');
  expect(rupees(0)).toBe('0');
});

test('toPaise accepts valid prices and rejects the rest', () => {
  expect(toPaise('120')).toBe(12000);
  expect(toPaise(' 99.5 ')).toBe(9950);
  expect(toPaise('99.99')).toBe(9999);
  expect(toPaise('')).toBeNull();
  expect(toPaise('12.345')).toBeNull();
  expect(toPaise('abc')).toBeNull();
  expect(toPaise('-5')).toBeNull();
});
