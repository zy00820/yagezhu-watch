import fetch from '@blueos.network.fetch'
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './supabaseConfig'

export function callRpc(rpcName, payload, options) {
  const opts = options || {}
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
    timeout: opts.timeout || 10000,
    success: function (response) {
      if (opts.success) opts.success(response)
    },
    fail: function (err, code) {
      if (opts.fail) opts.fail(err, code)
    }
  })
}

export function submitScore(deviceId, nickname, score) {
  callRpc(
    'submit_score',
    {
      p_device_id: deviceId,
      p_nickname: nickname,
      p_score: score
    },
    {
      success: function () {},
      fail: function (err) {
        console.error('提交成绩失败:', err)
      }
    }
  )
}
