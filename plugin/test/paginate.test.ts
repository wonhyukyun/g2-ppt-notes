import { test } from 'node:test';
import assert from 'node:assert/strict';
import { paginate, wrapText, textUnits } from '../src/paginate.ts';

test('한글은 2칸, 영문은 1칸', () => {
  assert.equal(textUnits('가나'), 4);
  assert.equal(textUnits('ab'), 2);
});

test('모든 줄이 폭을 넘지 않는다', () => {
  const text = '해결책: G2 안경에 현재 슬라이드의 노트를 바로 띄웁니다. Long English text also wraps correctly without breaking words awkwardly. 아주긴한글단어가띄어쓰기없이계속이어지는경우도강제로잘라야합니다';
  for (const line of wrapText(text, 20)) assert.ok(textUnits(line) <= 20, line);
});

test('영어 단어는 중간에서 자르지 않는다', () => {
  const lines = wrapText('hello wonderful world', 12);
  assert.deepEqual(lines, ['hello', 'wonderful', 'world']);
});

test('줄바꿈 유지 + 페이지 나누기', () => {
  const pages = paginate('1\n2\n3\n4\n5', 10, 2);
  assert.deepEqual(pages, ['1\n2', '3\n4', '5']);
});

test('빈 노트는 빈 페이지 하나', () => {
  assert.deepEqual(paginate('', 40, 7), ['']);
  assert.deepEqual(paginate('   \n\n', 40, 7), ['']);
});

test('페이지가 빈 줄로 시작하지 않는다', () => {
  const pages = paginate('a\nb\n\nc', 10, 2);
  assert.deepEqual(pages, ['a\nb', 'c']);
});
