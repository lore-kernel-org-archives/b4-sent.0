From: bob <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 01:25:36 +0530
Subject: [PATCH] smb: client: don't let the mfsymlinks probe overwrite an
 earlier error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-c1-cifs-mfsymlinks-rc-v1-1-96b7d8892123@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXM0Q6CMAyF4VchvbYJ64zJfBXjhZROCjLNigZCe
 HenXH7JOf8KJlnF4FytkOWjps9U4A4VcHdLd0Fti4FqOjmqPUadkR2yRsMx2jI+NA2GmTE0R+9
 JQmiFoPxfWcr4375cd9u76YWnXxC27Quh9/QyfQAAAA==
X-Change-ID: 20261203-fix-c1-cifs-mfsymlinks-rc-9b4332e99de2
To: Paulo Alcantara <pc@manguebit.org>, Namjae Jeon <linkinjeon@kernel.org>, 
 Ronnie Sahlberg <ronniesahlberg@gmail.com>, 
 Shyam Prasad N <sprasad@microsoft.com>, Tom Talpey <tom@talpey.com>, 
 Bharath SM <bharathsm@microsoft.com>, David Howells <dhowells@redhat.com>
Cc: linux-cifs@vger.kernel.org, samba-technical@lists.samba.org, 
 bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796241336; l=3520;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=RwnCEtWf8FzjIrvnXA6Ye6QwO4S+GdUhawsF0bSyQCQ=;
 b=TPuIor7kT1DDZdcohACjxKXqledV6lHt7JbKW6Zzcq48Kl6fQR/iYRBkMAuC7QBMVLfx1OQnt
 R6LYg+0FiZEA0lV69iGRLpUWbXqYveDk6dHkDvpmqHzZmXwsiEYizdo
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 7c4bf530aefa ("smb: client: avoid breaking the file lease when
probing mfsymlinks") switched the Minshall+French symlink probe in
cifs_get_fattr() and smb311_posix_get_fattr() from storing its result in
a throw-away 'tmprc' to assigning it to 'rc':

	if (sbflags & CIFS_MOUNT_MF_SYMLINKS) {
		rc = cifs_check_mf_symlink(...);
	}

At that point 'rc' may already hold an error from the reparse point
handling above (reparse_info_to_fattr() or the reparse handling in
smb311_posix_get_fattr()), which fills in the fattr and still returns
the error. cifs_check_mf_symlink() returns 0 for everything that does
not look like an mfsymlink (it only fails with -ENOMEM), so the earlier
error is lost.

Example, on a mount with "mfsymlinks": the server returns a malformed
symlink reparse point and parse_reparse_point() fails with -EIO.
reparse_info_to_fattr() still fills the fattr afterwards, with the mode
taken from the reparse tag (S_IFLNK) and no target. The probe is skipped
by couldbe_mf_symlink() and returns 0, so the caller sees success. A new
lookup then instantiates a symlink without a target (readlink() fails
with -EOPNOTSUPP instead of the lookup failing), and a revalidation
keeps serving the previously cached target. Before the commit above the
probe result was ignored, so without the cifsacl and modefromsid mount
options the reparse error was returned.

With those options the same error can already be overwritten by the
following cifs_acl_to_fattr() assignment in cifs_get_fattr(). That is
older than the commit above and is not addressed here.

Only run the probe when no error has been seen so far, so that the
earlier error is returned as it was before.

This issue was found by manual code review with the help of an AI coding
assistant (Claude Opus 5.5), which also drafted this patch. It has been
compile-tested with W=1 and smatch on x86_64 allmodconfig (no new
warnings; smatch reports the same two pre-existing warnings in this file
before and after). It has not been runtime-tested and no reproducer was
built: the failure needs a server returning a malformed reparse point on
an mfsymlinks mount.

Fixes: 7c4bf530aefa ("smb: client: avoid breaking the file lease when probing mfsymlinks")
Signed-off-by: bob <bobmcd@tuta.io>
---
smb: client: don't let the mfsymlinks probe overwrite an earlier error
---
 fs/smb/client/inode.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/smb/client/inode.c b/fs/smb/client/inode.c
index 2647785ec1e4..70f3a86014a5 100644
--- a/fs/smb/client/inode.c
+++ b/fs/smb/client/inode.c
@@ -1440,7 +1440,7 @@ static int cifs_get_fattr(struct cifs_open_info_data *data,
 
 
 	/* check for Minshall+French symlinks */
-	if (sbflags & CIFS_MOUNT_MF_SYMLINKS) {
+	if (!rc && (sbflags & CIFS_MOUNT_MF_SYMLINKS)) {
 		rc = cifs_check_mf_symlink(xid, tcon, cifs_sb, full_path,
 					   *inode, fattr);
 	}
@@ -1540,7 +1540,7 @@ static int smb311_posix_get_fattr(struct cifs_open_info_data *data,
 	 * 3. Tweak fattr based on mount options
 	 */
 	/* check for Minshall+French symlinks */
-	if (cifs_sb_flags(cifs_sb) & CIFS_MOUNT_MF_SYMLINKS) {
+	if (!rc && (cifs_sb_flags(cifs_sb) & CIFS_MOUNT_MF_SYMLINKS)) {
 		rc = cifs_check_mf_symlink(xid, tcon, cifs_sb, full_path,
 					   inode, fattr);
 	}

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-c1-cifs-mfsymlinks-rc-9b4332e99de2

Best regards,
--  
bob <bobmcd@tuta.io>

