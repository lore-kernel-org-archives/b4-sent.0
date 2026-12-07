From: Jvc0n <jvc0n@proton.me>
Date: Mon, 07 Dec 2026 12:58:03 +0100
Subject: [PATCH] audit: only reuse a child record that shares the parent's
 name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-audit-child-pairing-v1-1-c7eb4c5c1cd7@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBG4avIrDtgoiS0VyldxGSqfympJFEE8
 e6m7fJbvLdTlgTJdGt2SrIi4xMr1KUhP7k4CiNUk261Ubq17JaAwn7CO/DskBBHvqrQKW+skd5
 SLeckT2y/6/3xd16Gl/jyXdFxnBQG6cN3AAAA
X-Change-ID: 20261207-audit-child-pairing-91d31c676e47
To: Paul Moore <paul@paul-moore.com>, Eric Paris <eparis@redhat.com>
Cc: Al Viro <viro@zeniv.linux.org.uk>, 
 Ricardo Robaina <rrobaina@redhat.com>, audit@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Jvc0n <jvc0n@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796644682; l=6725;
 i=jvc0n@proton.me; s=20261207; h=from:subject:message-id;
 bh=JNm78T+PKSx6MF9UKw4G8M5UVH1V7czmNUb2BPyjAys=;
 b=b++YxoQYeW07e0kYj+kBIfZ4wImIg7vKeFafYs5ntUA15MruG9Zlrm0XOE509VqRR/mTafDda
 dhL/OBQG6BGCEjnZk/pymoH1X5x++8erYZFTFaB+8B3NPN2cBC5RYxP
X-Developer-Key: i=jvc0n@proton.me; a=ed25519;
 pk=bjnIs3tkqVbQXzu6hIJzN3qWdO8tx3xnaD/i7xZJscs=
X-Endpoint-Received: by B4 Relay for jvc0n@proton.me/20261207 with auth_id=1778
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__audit_inode_child() looks for an existing PATH record of the child
before it adds a new one. Since commit 57c59f5837bd ("audit: fix
filename matching in __audit_inode() and __audit_inode_child()") the
search no longer checks that a candidate belongs to the parent it has
found: it skips found_parent->name_len bytes of the candidate's name and
compares the rest with the dentry name, or compares the whole name when
that is a bare file name. A record added for a file of the same name in
another directory can then match.

For rename("/tmp/a/f", "/tmp/b/f") over an existing /tmp/b/f, the source
is recorded first as DELETE "/tmp/a/f". The call for the target finds
the parent "/tmp/b/" and then the source's record, because both parents
have the same length. The target's inode goes into the source's record
and the target gets no record of its own: a "-F dir=" rule logs the
target's inode under the source's name, and a watch on /tmp/a/f does not
fire. The lengths do not matter for relative names: "mv f ../b/" run
inside /tmp/a calls renameat2(AT_FDCWD, "f", <fd of /tmp/b>, "f"), and
rename("f", "../b/f") matches through the bare name. RENAME_EXCHANGE and
a rename in the other direction get the same wrong inodes.

Since commit c8a3dfe73159 ("audit: merge loops in __audit_inode_child()")
a candidate seen before the parent record is compared with its own
parent length instead, so the target of a symlink can match:
symlink("elsewhere/f", "/tmp/b/f") records the new symlink as CREATE
"elsewhere/f".

Bring back the check that commit 4fa6b5ecbf09 ("audit: overhaul
__audit_inode_child to accomodate retrying") had: once the parent record
is found, only a record that shares its name, as the records added here
do, can be the child. Comparing the strings is not enough: two names
that read the same can be relative to different directories. A
candidate seen before the parent record is dropped unless it shares the
parent's name. Nothing changes when no parent record is found.

Fixes: 57c59f5837bd ("audit: fix filename matching in __audit_inode() and __audit_inode_child()")
Fixes: c8a3dfe73159 ("audit: merge loops in __audit_inode_child()")
Signed-off-by: Jvc0n <jvc0n@proton.me>
---
Reproducer:

	mkdir -p /tmp/t/a /tmp/t/b
	touch /tmp/t/a/f /tmp/t/b/f
	auditctl -w /tmp/t/a/f -p wa -k t
	mv /tmp/t/a/f /tmp/t/b/f
	ausearch -i -k t | grep type=PATH

Without the patch this prints nothing. With it the rename is logged with
DELETE records for /tmp/t/a/f and /tmp/t/b/f, each with its own inode,
and a CREATE record for /tmp/t/b/f.

Tested in a QEMU guest with auditd, on 7.4-rc5 (d14d00a5fea1) with and
without this patch, and with the patch on audit/dev (b578f5f0ec).

Renames over an existing file of the same name in a sibling directory:
absolute paths with parents of the same length, RENAME_EXCHANGE, the
other direction, "mv f ../b/" and rename("f", "../b/f") run inside the
source directory, renameat2() of "./f" relative to two directory file
descriptors, and RENAME_EXCHANGE that way. Without the patch every one
of them, when allowed, leaves a record with the wrong inode, and a watch
on the source sees nothing for the four that move the source away
("mv f ../b/" included). With it every child record carries the inode
of the file its name refers to and the watch fires. symlink() with a
target that ends in the new name ("elsewhere/f", and the new path with a
trailing slash) is now recorded under the new name.

A matrix of 264 cases in one directory (unlink, rmdir, rename,
RENAME_EXCHANGE, rename between two links of one inode, open(O_CREAT),
mkdir, mknod, link, symlink; allowed, or refused by DAC, Landlock,
AppArmor or a read-only mount; "-w", "-F path=", "-F dir=" and syscall
rules) gives the same records with and without the patch, inode numbers
included. audit-testsuite file_create, file_delete and file_rename give
the same results. A new test, tests/file_rename_xdir, fails without the
patch and passes with it; I will send it to audit-testsuite.

Kernels before c8a3dfe73159 have the two-loop version of this function.
There the fix should be the check 57c59f5837bd removed:

	if (found_parent && (n->name != found_parent->name))
		continue;

I have not tested that on a stable tree.

Records with a name of their own (AUDIT_TYPE_UNKNOWN) no longer match as
the child once a parent record is found. In everything I ran the only
such record was the target of symlink(), which is not a path of the
operation. If there is a case where one should still match, please tell
me.

Once the parent is known, a pointer compare runs before the string
compare; nothing changes when no parent record is found.

Assisted-by: Claude Code
---
 kernel/auditsc.c | 26 ++++++++++++++++++--------
 1 file changed, 18 insertions(+), 8 deletions(-)

diff --git a/kernel/auditsc.c b/kernel/auditsc.c
index 31c45f681b..2377922020 100644
--- a/kernel/auditsc.c
+++ b/kernel/auditsc.c
@@ -2422,27 +2422,37 @@ void __audit_inode_child(struct inode *parent,
 		     !audit_compare_dname_path(dname, n->name->name, n->name_len))) {
 			n->type = AUDIT_TYPE_PARENT;
 			found_parent = n;
-			if (found_child)
+			/* a child seen before the parent has to share its name */
+			if (found_child && found_child->name == n->name)
 				break;
+			found_child = NULL;
 			continue;
 		}
 
-		/* is there a matching child entry? */
+		/*
+		 * is there a matching child entry?  Once the parent is known,
+		 * only a record that shares its name can be the child: another
+		 * name may be relative to another directory, even if it reads
+		 * the same.
+		 */
 		if (!found_child &&
 		    (n->type == type || n->type == AUDIT_TYPE_UNKNOWN) &&
-		    (!strcmp(dname->name, n->name->name) ||
+		    (found_parent ?
+		     n->name == found_parent->name &&
 		     !audit_compare_dname_path(dname, n->name->name,
-						found_parent ?
-						found_parent->name_len :
-						AUDIT_NAME_FULL))) {
-			if (n->type == AUDIT_TYPE_UNKNOWN)
-				n->type = type;
+					       found_parent->name_len) :
+		     (!strcmp(dname->name, n->name->name) ||
+		      !audit_compare_dname_path(dname, n->name->name,
+						AUDIT_NAME_FULL)))) {
 			found_child = n;
 			if (found_parent)
 				break;
 		}
 	}
 
+	if (found_child && found_child->type == AUDIT_TYPE_UNKNOWN)
+		found_child->type = type;
+
 	if (!found_parent) {
 		/* create a new, "anonymous" parent record */
 		n = audit_alloc_name(context, AUDIT_TYPE_PARENT);

---
base-commit: b578f5f0ec78ad6cd189ecec4a8ad7fbe1a087ab
change-id: 20261207-audit-child-pairing-91d31c676e47

Best regards,
--  
Jvc0n <jvc0n@proton.me>

