import type { SupabaseClient } from '@supabase/supabase-js';

export type Role = 'owner' | 'admin' | 'staff';

export type Member = {
  user_id: string;
  email: string;
  full_name: string | null;
  role: Role;
  mfa_enabled: boolean;
  created_at: string;
  /** Missing until the database update is run; 2FA is then on for everyone. */
  mfa_required?: boolean;
  last_sign_in_at?: string | null;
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

/** Promote a member to super admin (owner). */
export async function grantSuperAdmin(db: SupabaseClient, userId: string): Promise<string | null> {
  const { error } = await db.rpc('grant_super_admin', { p_user: userId });
  return error ? error.message : null;
}

/** Step a super admin down to admin. */
export async function revokeSuperAdmin(db: SupabaseClient, userId: string): Promise<string | null> {
  const { error } = await db.rpc('revoke_super_admin', { p_user: userId });
  return error ? error.message : null;
}

/** Clear a member's 2FA so they set it up again on next sign-in. */
export async function resetMemberMfa(db: SupabaseClient, userId: string): Promise<string | null> {
  const { error } = await db.rpc('reset_member_mfa', { p_user: userId });
  return error ? error.message : null;
}

/** Ask this person for a phone code at sign-in, or not. */
export async function setMemberMfa(db: SupabaseClient, userId: string, required: boolean): Promise<string | null> {
  const { error } = await db.rpc('set_member_mfa', { p_user: userId, p_required: required });
  return error ? error.message : null;
}

export async function signOutMember(db: SupabaseClient, userId: string): Promise<string | null> {
  const { error } = await db.rpc('sign_out_member', { p_user: userId });
  return error ? error.message : null;
}

export const ROLE_LABEL: Record<Role, string> = { owner: 'Super Admin', admin: 'Admin', staff: 'Kitchen staff' };
