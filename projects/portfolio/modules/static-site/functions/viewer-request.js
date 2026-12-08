// CloudFront Function (cloudfront-js-2.0), runs on every request before the cache.
// 1. www.<domain>  -> 301 to <domain>, keeping path and query string
// 2. /path/ or /path -> /path/index.html (static site folders on a private S3 origin)

function queryString(qs) {
  var parts = [];
  for (var key in qs) {
    if (qs[key].multiValue) {
      qs[key].multiValue.forEach(function (v) { parts.push(key + '=' + v.value); });
    } else {
      parts.push(key + '=' + qs[key].value);
    }
  }
  return parts.length ? '?' + parts.join('&') : '';
}

function handler(event) {
  var request = event.request;
  var host = request.headers.host.value;

  if (host.startsWith('www.')) {
    return {
      statusCode: 301,
      statusDescription: 'Moved Permanently',
      headers: {
        location: { value: 'https://' + host.substring(4) + request.uri + queryString(request.querystring) }
      }
    };
  }

  var uri = request.uri;
  if (uri.endsWith('/')) {
    request.uri = uri + 'index.html';
  } else if (!uri.split('/').pop().includes('.')) {
    request.uri = uri + '/index.html';
  }
  return request;
}
