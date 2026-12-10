From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 07:55:00 +0000
Subject: [meta-filesystems][PATCH 2/2] smbnetfs: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-filesystems-v1-2-8ae63e0e278d@ericsson.com>
References: <20261210-https_meta-filesystems-v1-0-8ae63e0e278d@ericsson.com>
In-Reply-To: <20261210-https_meta-filesystems-v1-0-8ae63e0e278d@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889302; l=1143;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=cCr9/90fhlI2qQA8JlCD1H00sSgP9v51lvN/RHNZ9Xc=;
 b=g+vjkRHo6abwwggOvrJSjUkbfxynC1Lwh5erqynJ8MxcPwfGXndETH0P3CgEFdRwfqDP/zW0E
 0+BVqlhVjyqCmaRsu728na+AqiNtS7XTnTk8o/eVm7jK7nHDax2WOyY
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fetch over https instead of the unauthenticated git:// protocol.

The old sourceforge gitroot host is gone; use the git.code.sf.net
repository.

Verified with 'bitbake -c fetch smbnetfs' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb b/meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb
index 97c7ad396e..32e240c61a 100644
--- a/meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb
+++ b/meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb
@@ -20,7 +20,7 @@ PV = "0.6.3"
 
 SRCREV = "736d5e599df3bebce3450125118ac2e70358b0c9"
 
-SRC_URI = "git://smbnetfs.git.sourceforge.net/gitroot/smbnetfs/smbnetfs;branch=master \
+SRC_URI = "git://git.code.sf.net/p/smbnetfs/git;protocol=https;branch=master \
            file://configure.patch \
            file://Using-PKG_CHECK_MODULES-to-found-headers-and-libraries.patch"
 

-- 
2.43.0

