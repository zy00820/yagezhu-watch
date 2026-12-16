import fetch from '@blueos.network.fetch'

// 恒擎云 Supabase 后端
export const HQ_URL = 'https://dtqvmhknipzqbuflutob.supabase.co'
export const HQ_KEY = 'sb_publishable_csJKpjMoN2IN4Vezf6wfTw_jtQiEUF9'

// 辅助激活网页（GitHub Pages）
export const HELPER_URL = 'https://zy00820.github.io/yagezhu-watch/'
export const QR_API = 'https://api.qrserver.com/v1/create-qr-code/?size=152x152&margin=0&data='

function parseError(data, code) {
  let msg = '网络请求失败'
  if (code) msg = '网络请求失败(' + code + ')'
  try {
    const obj = typeof data === 'string' ? JSON.parse(data) : data
    if (obj && (obj.message || obj.errMsg || obj.error_description || obj.error)) {
      msg = obj.message || obj.errMsg || obj.error_description || obj.error
    }
  } catch (e) {}
  return msg
}

export function hqRpc(name, body) {
  return new Promise((resolve, reject) => {
    try {
      fetch.fetch({
        url: HQ_URL + '/rest/v1/rpc/' + name,
        method: 'POST',
        responseType: 'json',
        header: {
          apikey: HQ_KEY,
          Authorization: 'Bearer ' + HQ_KEY,
          'Content-Type': 'application/json'
        },
        data: JSON.stringify(body || {}),
        timeout: 12000,
        success: (res) => {
          const code = (res && (res.code || res.statusCode)) || 200
          let data = res && res.data !== undefined ? res.data : res
          if (typeof data === 'string') {
            try {
              data = JSON.parse(data)
            } catch (e) {}
          }
          if (code >= 400) {
            reject(new Error(parseError(data, code)))
          } else {
            resolve(data)
          }
        },
        fail: (data, code) => {
          reject(new Error(parseError(data, code)))
        }
      })
    } catch (e) {
      reject(e)
    }
  })
}
