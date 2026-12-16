import fetch from '@blueos.network.fetch'
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './supabaseConfig'

export function callRpcP(rpcName, payload, timeout) {
  return new Promise((resolve, reject) => {
    try {
      fetch.fetch({
        url: SUPABASE_URL + '/rest/v1/rpc/' + rpcName,
        method: 'POST',
        header: {
          apikey: SUPABASE_ANON_KEY,
          Authorization: 'Bearer ' + SUPABASE_ANON_KEY,
          'Content-Type': 'application/json',
          Accept: 'application/json'
        },
        data: JSON.stringify(payload || {}),
        responseType: 'json',
        timeout: timeout || 12000,
        success: (res) => {
          const code = (res && (res.code || res.statusCode)) || 200
          let data = res && res.data !== undefined ? res.data : res
          if (typeof data === 'string') {
            try {
              data = JSON.parse(data)
            } catch (e) {}
          }
          if (code >= 400) {
            const msg =
              (data && (data.message || data.error || data.hint)) ||
              '服务异常(' + code + ')'
            reject(new Error(msg))
          } else {
            resolve(data)
          }
        },
        fail: (err, code) => {
          let msg = '网络请求失败'
          try {
            const obj = typeof err === 'string' ? JSON.parse(err) : err
            if (obj && (obj.message || obj.errMsg)) msg = obj.message || obj.errMsg
          } catch (e) {}
          reject(new Error(msg))
        }
      })
    } catch (e) {
      reject(e)
    }
  })
}

export function submitScore(deviceId, nickname, score) {
  return callRpcP('submit_score', {
    p_device_id: deviceId,
    p_nickname: nickname,
    p_score: score
  }).catch(() => null)
}
