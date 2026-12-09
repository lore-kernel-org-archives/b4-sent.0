From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 09 Dec 2026 11:37:10 +0000
Subject: [PATCH] selinux: take the inode reference before unlisting it in
 sb_finish_set_opts()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selinux-isec-igrab-v1-1-05173c1bbc4e@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAxA0atI1gZsBMfOVcSFrRmNSGdoVATx7
 nZ0+Rb/H6AchRXe2QGRN1H5hgSTZ+DHLgyM0icDFVQZKiwqzxLWHUXZowyxc1haolfvrKlNBSn
 8Rf7Ifk+b9rGubmK//E9wnhdl3tC9dgAAAA==
X-Change-ID: 20261209-selinux-isec-igrab-39227db91816
To: Paul Moore <paul@paul-moore.com>, 
 Stephen Smalley <stephen.smalley.work@gmail.com>, 
 Ondrej Mosnacek <omosnacek@gmail.com>
Cc: selinux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816232; l=4082;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=K523MOBclIQNvqFUV5AZ+Wsca0cy/w3i1/XXcQaL5yo=;
 b=GDS3DQGmVwpXBxYwV6ntgf6a5Qd3xWcRMdTi0j0DxAGZ+7qUnyAc3f+6X6PAthYl418O03s48
 G3pgAoyw9wJCXBLRqhGzVwvyP4HEp2s3iN2E3ABbqQpVKPqIzyz34dK
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sb_finish_set_opts() walks the superblock's list of inodes whose labelling
was deferred. For each one it removes the isec from the list, drops
isec_lock and only then calls igrab() on the inode, which it holds no
reference to.

inode_free_security() only takes isec_lock when the isec is still on the
list. Once the loop has unlisted it, a concurrent eviction skips the lock
and the inode can be freed before igrab() runs, so igrab() reads freed
memory.

Call igrab() before list_del_init(), while isec_lock is held and the isec
is still listed. An eviction that has reached inode_free_security() then
waits for isec_lock, so the inode stays allocated, and igrab() returns
NULL for an inode that is already being freed. The lock order this adds,
isec_lock then inode->i_lock, matches the existing callers: the
security_d_instantiate() path takes isec_lock before the dcache takes
i_lock, and nothing takes isec_lock under i_lock.

btrfs had the same pattern in btrfs_destroy_delalloc_inodes(), which
syzbot reported as a slab-use-after-free in igrab().

Reproduced on 7.4-rc6 (arm64, QEMU, KASAN + PROVE_LOCKING) with a
diagnostic-only msleep() after the spin_unlock() and a tmpfs file
unlinked inside that window during the first policy load:

  BUG: KASAN: slab-use-after-free in igrab+0x24/0x250
  Write of size 4 at addr ... by task cat
   igrab
   sb_finish_set_opts
   selinux_set_mnt_opts
   delayed_superblock_init
   iterate_supers
   selinux_complete_init
   selinux_policy_commit
   sel_write_load
  Freed by task 0:
   kmem_cache_free
   shmem_free_in_core_inode
   i_callback
   rcu_core

With this change and the same delay, 40 of 40 in-window unlinks gave
no KASAN report and no lockdep splat. Without the injected delay the
window is a few instructions wide, and it is only open while a policy
is first loaded or a superblock is first initialised.

This issue was found and the fix written with AI assistance.

Fixes: c9180a57a9ab ("Security: add get, set, and cloning of superblock security information")
---
Notes for reviewers (not for the commit):
- Reachability: the window only exists while a superblock's deferred
  inode list is walked, which is the first policy load or the first
  initialisation of a superblock. Both need privilege, so I am treating
  this as an ordinary bug fix, not a security report.
- The reproducer needs a diagnostic msleep() after the spin_unlock() to
  hit the window on demand; without it I have not seen it trigger. The
  diagnostic patch and the initramfs script are available on request.
- The new nesting is isec_lock -> inode->i_lock. I found no path that
  takes isec_lock under i_lock (every security_d_instantiate() caller in
  fs/dcache.c runs before the dcache takes i_lock), and the patched run
  under PROVE_LOCKING was clean.
- Found and fixed with AI assistance, per
  Documentation/process/coding-assistants.rst.
---
 security/selinux/hooks.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/security/selinux/hooks.c b/security/selinux/hooks.c
index 5f6a81868341..3aed44c76e33 100644
--- a/security/selinux/hooks.c
+++ b/security/selinux/hooks.c
@@ -601,10 +601,16 @@ static int sb_finish_set_opts(struct super_block *sb)
 		struct inode_security_struct *isec =
 				list_first_entry(&sbsec->isec_head,
 					   struct inode_security_struct, list);
-		struct inode *inode = isec->inode;
+		struct inode *inode;
+
+		/*
+		 * Take the reference while isec is still listed: once it is
+		 * off the list, inode_free_security() no longer waits for
+		 * isec_lock and the inode can be freed under us.
+		 */
+		inode = igrab(isec->inode);
 		list_del_init(&isec->list);
 		spin_unlock(&sbsec->isec_lock);
-		inode = igrab(inode);
 		if (inode) {
 			if (!IS_PRIVATE(inode))
 				inode_doinit_with_dentry(inode, NULL);

---
base-commit: b83b037f934ea2bca81cc159e11e6814bb435ac7
change-id: 20261209-selinux-isec-igrab-39227db91816

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

