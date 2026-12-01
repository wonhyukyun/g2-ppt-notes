// PowerPoint 없이 테스트하기 위한 데모 슬라이드
const DECK = [
  '안녕하세요, 오늘 발표를 맡은 OOO입니다.\n먼저 오늘 다룰 내용을 간단히 소개하겠습니다.',
  '문제 정의: 발표 중에 노트를 보려면 고개를 숙이거나 노트북 화면을 봐야 합니다.\n청중과 눈을 맞추기 어렵고 흐름이 끊깁니다.',
  '해결책: G2 안경에 현재 슬라이드의 노트를 바로 띄웁니다.\nPC의 PowerPoint가 넘어가면 안경도 자동으로 따라갑니다.\n링이나 터치패드로 슬라이드를 넘길 수도 있습니다.\n\n긴 노트는 여러 페이지로 나뉘고, 위아래 스크롤로 넘겨 볼 수 있습니다. 이 슬라이드는 일부러 노트를 길게 써서 페이지 나눔이 잘 되는지 확인하기 위한 예시입니다. Long English text also wraps correctly on the glasses display without breaking words awkwardly.',
  '',
  '마무리: 질문 받겠습니다. 감사합니다!',
];

export function createDemoSource() {
  let idx = 1;
  return {
    name: 'demo',
    async read() {
      return {
        status: 'ok',
        slide: idx,
        total: DECK.length,
        inShow: true,
        title: 'Demo.pptx',
        notes: DECK[idx - 1],
      };
    },
    async command(action, n) {
      if (action === 'next') idx = Math.min(DECK.length, idx + 1);
      else if (action === 'prev') idx = Math.max(1, idx - 1);
      else if (action === 'goto' && Number.isInteger(n)) idx = Math.min(DECK.length, Math.max(1, n));
      else throw new Error('unknown action');
      return 'OK';
    },
  };
}
