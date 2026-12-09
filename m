From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 09 Dec 2026 14:27:57 +0000
Subject: [PATCH v2] selinux: take the inode reference before unlisting it
 in sb_finish_set_opts()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selinux-isec-igrab-v2-1-8758b9dfd660@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0K6dghTFMSV9zAs2jLCoILpAEIId
 xdw7/Il778/KyHPJOoSzMrTwMJts4I+BMpVpikJuFhZ6UgnqKMMhJ7c9COwkAMuvbEQZ1qnhc3
 wjIlah29Pdx736C3/sfS2Jtdtpc2oWLrWT/vrgJv392BAQIhOmMYOrXVHutbmRSLmM5EPXRv2D
 5Uvy/IFpGwD5M4AAAA=
X-Change-ID: 20261209-selinux-isec-igrab-39227db91816
To: Paul Moore <paul@paul-moore.com>, 
 Stephen Smalley <stephen.smalley.work@gmail.com>, 
 Ondrej Mosnacek <omosnacek@gmail.com>
Cc: Al Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, selinux@vger.kernel.org, 
 linux-kernel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796826477; l=5170;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=8JZUJdVRr7IraekSwSuJzsEeGd0dCoaIqAXDxfnZtCU=;
 b=ju59JqzcnwcN3PD1r9e8J3aGvGF+EFrVy9EBq3tveIaPYbRiLHrx9Kmxnm3dnlnjTY/xtRZiA
 i7LIa0EU+dxAi1ROIjRmLuQpagRO+HHxD4AIuQNXIWEF6ATMCW989AH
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

Unlist the isec with list_del_init_careful(). inode_free_security()
checks the list with list_empty_careful() without the lock, and the
release pairs with it, so an eviction cannot see the isec as unlisted
before igrab() has finished with the inode.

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

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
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
Changes in v2:
- Add the missing Signed-off-by (Stephen Smalley, Sashiko).
- Unlist with list_del_init_careful() so the release pairs with the
  lockless list_empty_careful() in inode_free_security() (Sashiko).
- Fixes: 1da177e4c3f4. c9180a57a9ab only moved code that already
  dropped isec_lock before igrab() (Stephen Smalley).
- Cc Al Viro and Christian Brauner, as Stephen did on v1.
- Retested with the v2 code: 40 of 40 in-window unlinks, no KASAN, no
  lockdep splat; the original order still reports the igrab() UAF.
- Link to v1: https://patch.msgid.link/20261209-selinux-isec-igrab-v1-1-05173c1bbc4e@jamessawyer.co.uk
---
 security/selinux/hooks.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/security/selinux/hooks.c b/security/selinux/hooks.c
index 5f6a81868341..48b27fad02d1 100644
--- a/security/selinux/hooks.c
+++ b/security/selinux/hooks.c
@@ -601,10 +601,18 @@ static int sb_finish_set_opts(struct super_block *sb)
 		struct inode_security_struct *isec =
 				list_first_entry(&sbsec->isec_head,
 					   struct inode_security_struct, list);
-		struct inode *inode = isec->inode;
-		list_del_init(&isec->list);
+		struct inode *inode;
+
+		/*
+		 * Take the reference while isec is still listed: once it is
+		 * off the list, inode_free_security() no longer waits for
+		 * isec_lock and the inode can be freed under us. The release
+		 * in list_del_init_careful() pairs with list_empty_careful()
+		 * there, so igrab() is done before the isec looks unlisted.
+		 */
+		inode = igrab(isec->inode);
+		list_del_init_careful(&isec->list);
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

