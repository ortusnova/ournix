import type { PageLoad } from './$types';
import { error } from '@sveltejs/kit';

export const load: PageLoad = async ({ params, fetch }) => {
  const res = await fetch(`/api/blueprints/${params.code}`);
  if (!res.ok) {
    throw error(res.status, `Blueprint '${params.code}' not found`);
  }
  const blueprint = await res.json();
  return { blueprint };
};
