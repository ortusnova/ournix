import type { RequestHandler } from './$types';
import { env } from '$env/dynamic/private';

const BACKEND_URL = (env.OURNIX_BACKEND_URL || 'http://127.0.0.1:8000').replace(/\/$/, '');

async function proxyRequest(event: Parameters<RequestHandler>[0]): Promise<Response> {
  const path = event.params.path;
  const search = event.url.search;
  const targetUrl = `${BACKEND_URL}/api/${path}${search}`;

  const headers = new Headers();
  const contentType = event.request.headers.get('content-type');
  if (contentType) {
    headers.set('content-type', contentType);
  }

  const init: RequestInit = {
    method: event.request.method,
    headers
  };

  if (event.request.method !== 'GET' && event.request.method !== 'HEAD') {
    init.body = await event.request.arrayBuffer();
  }

  const upstream = await fetch(targetUrl, init);
  return new Response(upstream.body, {
    status: upstream.status,
    statusText: upstream.statusText,
    headers: upstream.headers
  });
}

export const GET: RequestHandler = proxyRequest;
export const POST: RequestHandler = proxyRequest;
export const PUT: RequestHandler = proxyRequest;
export const DELETE: RequestHandler = proxyRequest;
