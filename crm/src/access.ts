import type { SupabaseClient } from '@supabase/supabase-js';
import type { Role } from './members';

export type Access =
  | { step: 'signed-out' }
  | { step: 'not-admin'; email: string }
  | { step: 'enroll' }
  | { step: 'verify'; factorId: string }
  | { step: 'ready'; email: string; role: Role };

/**
 * Works out which screen to show. The database enforces the same rules, so
 * this decides only what is displayed.
 */
export async function getAccess(db: SupabaseClient): Promise<Access> {
  const { data: sessionData, error: sessionError } = await db.auth.getSession();
  if (sessionError) throw sessionError;
  const user = sessionData.session?.user;
  if (!user) return { step: 'signed-out' };

  const { data: admin, error: adminError } = await db
    .from('admin_users')
    .select('*')
    .eq('user_id', user.id)
    .maybeSingle();
  if (adminError) throw adminError;
  const email = user.email ?? '';
  if (!admin) return { step: 'not-admin', email };

  // A Super Admin can switch this person's 2FA off; the database agrees.
  const role = admin.role as Role;
  if (admin.mfa_required === false) return { step: 'ready', email, role };

  const { data: level, error: levelError } = await db.auth.mfa.getAuthenticatorAssuranceLevel();
  if (levelError) throw levelError;
  if (level.currentLevel === 'aal2') return { step: 'ready', email, role };

  const { data: factors, error: factorError } = await db.auth.mfa.listFactors();
  if (factorError) throw factorError;
  const verified = factors.totp[0];
  return verified ? { step: 'verify', factorId: verified.id } : { step: 'enroll' };
}
