import type { SupabaseClient } from '@supabase/supabase-js';

export type Role = 'owner' | 'admin' | 'staff';

export type Member = {
  user_id: string;
  email: string;
  full_name: string | null;
  role: Role;
  mfa_enabled: boolean;
  created_at: string;
};

export async function loadMembers(db: SupabaseClient): Promise<Member[]> {
  const { data, error } = await db.rpc('admin_members');
  if (error) throw error;
  return (data ?? []) as Member[];
}

/** Each action resolves to an error message, or null on success. */
export async function addAdmin(db: SupabaseClient, email: string, role: Role): Promise<string | null> {
  const { error } = await db.rpc('add_admin', { p_email: email.trim(), p_role: role });
  return error ? error.message : null;
}

export async function setRole(db: SupabaseClient, userId: string, role: Role): Promise<string | null> {
  const { error } = await db.rpc('set_admin_role', { p_user: userId, p_role: role });
  return error ? error.message : null;
}

export async function removeAdmin(db: SupabaseClient, userId: string): Promise<string | null> {
  const { error } = await db.rpc('remove_admin', { p_user: userId });
  return error ? error.message : null;
}

export const ROLE_LABEL: Record<Role, string> = { owner: 'Owner', admin: 'Admin', staff: 'Kitchen staff' };
