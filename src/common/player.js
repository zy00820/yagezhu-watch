import storage from '@blueos.storage.storage'

export const SCORE_KEY = 'yagezhu_score'
export const DEVICE_KEY = 'yagezhu_device_id'
export const NICKNAME_KEY = 'yagezhu_nickname'
export const DEFAULT_SCORE = 500

function read(key) {
  try {
    const v = storage.getSync({ key: key })
    if (v === '' || v === null || v === undefined) return null
    return v
  } catch (e) {
    return null
  }
}

function write(key, value) {
  try {
    storage.set({ key: key, value: value })
  } catch (e) {
    console.error('保存失败:', key, e)
  }
}

export function getScore() {
  const v = read(SCORE_KEY)
  if (v === null) return DEFAULT_SCORE
  const n = Number(v)
  return isNaN(n) ? DEFAULT_SCORE : n
}

export function setScore(value) {
  write(SCORE_KEY, value)
}

export function getDeviceId() {
  let id = read(DEVICE_KEY)
  if (!id) {
    id = 'yz-' + Date.now().toString(36) + '-' + Math.floor(Math.random() * 1000000).toString(36)
    write(DEVICE_KEY, id)
  }
  return String(id)
}

export function getNickname() {
  let name = read(NICKNAME_KEY)
  if (!name) {
    name = '玩家' + (1000 + Math.floor(Math.random() * 9000))
    write(NICKNAME_KEY, name)
  }
  return String(name)
}

export function setNickname(name) {
  write(NICKNAME_KEY, name)
}
