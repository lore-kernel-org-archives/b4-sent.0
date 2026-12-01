From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 15:27:26 +0000
Subject: [PATCH] apparmor: don't take chroot root refs in
 d_namespace_path()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-apparmor-chroot-rel-v1-1-f075c3d7db40@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IIlr0KuIixolOaU2Y2CKId
 zety7f4/4BEwpSgKw4Q+nLisGbosgC32HUm5CkbjDKNNkqjjdHKOwi6RULYUOiFTVW13rtH3ao
 achmFPO//az/cTp/xSW77reA8L56WaaZ3AAAA
X-Change-ID: 20261201-apparmor-chroot-rel-6339ffc75905
To: John Johansen <john.johansen@canonical.com>, 
 Georgia Garcia <georgia.garcia@canonical.com>, 
 Paul Moore <paul@paul-moore.com>, James Morris <jmorris@namei.org>, 
 "Serge E. Hallyn" <serge@hallyn.com>
Cc: apparmor@lists.ubuntu.com, linux-security-module@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138846; l=2003;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=QrE/SxBFhaZ9dUriojXAPE8uZiHizIkgUs+ONNvWYL4=;
 b=WUIoKzOKrfbI2LcUZUvMBjuzUgoFXmscH5L9uQ2+ZKsv4gNB1lehXDjphO1da0p+U6mo/O4to
 Dv+A5PKoqbMAAeburR5sA28HCiYiuqOyDwSj87lG/uAtS167DzKqFaa
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The unix peer checks call aa_path_perm() under unix_state_lock().
For a chroot_relative profile, d_namespace_path() then does
get_fs_root() and path_put(), and dput() may sleep.

Snapshot the root under RCU and fs->seq, as d_path() does.
__d_path() only compares against the root.

Fixes: c05e705812d1 ("apparmor: add fine grained af_unix mediation")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on an Orange Pi 5 with a 7.3-based tree (KASAN + lockdep), a
chroot_relative profile and an AF_UNIX stress, on top of [1]:
133 "sleeping function called from invalid context" (dput) splats
without this patch, 0 with it on two boots. 7.4-rc1 base build only.
Independent of [1], which fixes the buffer allocation on the same path.
Claude (AI) helped write this patch; I reviewed and tested it.

[1] https://lore.kernel.org/r/20261121-apparmor-unix-peer-v1-1-99dd1cdb1e27@gmail.com
---
 security/apparmor/path.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/security/apparmor/path.c b/security/apparmor/path.c
index 2494e8101538..dfc782937e49 100644
--- a/security/apparmor/path.c
+++ b/security/apparmor/path.c
@@ -117,10 +117,17 @@ static int d_namespace_path(const struct path *path, char *buf, char **name,
 
 	/* resolve paths relative to chroot?*/
 	if (flags & PATH_CHROOT_REL) {
+		struct fs_struct *fs = current->fs;
 		struct path root;
-		get_fs_root(current->fs, &root);
+		unsigned int seq;
+
+		rcu_read_lock();
+		do {
+			seq = read_seqbegin(&fs->seq);
+			root = fs->root;
+		} while (read_seqretry(&fs->seq, seq));
 		res = __d_path(path, &root, buf, buflen);
-		path_put(&root);
+		rcu_read_unlock();
 	} else {
 		res = d_absolute_path(path, buf, buflen);
 		if (!our_mnt(path->mnt))

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261201-apparmor-chroot-rel-6339ffc75905

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

