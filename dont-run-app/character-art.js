// 두 화면(index.html, character.html)이 함께 쓰는 캐릭터 설정
// → 여기만 고치면 두 화면이 같이 바뀜

// 진화 기준: 며칠마다 한 단계 자라는지 (명세 F-03 대로 하려면 3)
const DAYS_PER_STAGE = 1;

// 캐릭터 그림 파일. 내 그림으로 바꾸려면 images 폴더의 파일을 바꾸거나 경로를 바꾸면 됨
// (png, jpg, gif, svg 모두 됨. 정사각형 그림이 가장 잘 맞음)
const CHARACTER_IMAGES = {
  egg:   "images/egg.svg",
  baby:  "images/baby.svg",
  adult: "images/adult.svg",
  dead:  "images/dead.svg",
};

const STAGES = [
  { key: "egg",   name: "알" },
  { key: "baby",  name: "아기" },
  { key: "adult", name: "어른" },
];

function startOfDay(d) { const x = new Date(d); x.setHours(0, 0, 0, 0); return x; }

/** 태어난 날 = 1일. 날짜(자정)가 바뀔 때마다 1씩 늘어남 */
function daysAlive(bornAt) {
  return Math.round((startOfDay(new Date()) - startOfDay(bornAt)) / 86400000) + 1;
}

/** 살아 있는 날 → 단계 번호 (0 = 알, 1 = 아기, 2 = 어른). 어른에서 멈춤 */
function stageIndex(days) {
  return Math.min(STAGES.length - 1, Math.max(0, Math.floor((days - 1) / DAYS_PER_STAGE)));
}

/** HP·태어난 때 → 보여 줄 그림 이름 (egg / baby / adult / dead) */
function characterKey(hp, bornAt) {
  if (hp <= 0) return "dead";
  return STAGES[stageIndex(daysAlive(bornAt))].key;
}

/** el 안에 캐릭터 그림을 넣음. 같은 그림이면 다시 안 그림 (깜빡임 방지) */
function setCharacterImage(el, key) {
  if (el.dataset.key === key) return;
  el.dataset.key = key;
  el.innerHTML = `<img src="${CHARACTER_IMAGES[key]}" alt="캐릭터">`;
}

// 그림을 미리 불러 둠 (모습이 바뀔 때 깜빡이지 않게)
Object.values(CHARACTER_IMAGES).forEach(src => { new Image().src = src; });
