From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/2] ceph: don't treat every LSM as one that uses
 security xattrs
Date: Sat, 02 Jan 2027 05:36:59 +0100
Message-Id: <20270102-ceph-security-xattr-wanted-v2-0-6c0a568374c3@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBAAv0L27Jq2okZP/MNwqGUra5SSbkEI4
 e8CfsDjJJOZCYQik8A1myBSz8KhWcDsMnC1bR6EXC0MRpmTNgeFjtoahVwXOY042JQifmyTqEJ
 7OVbOK2u88rAE2kiehy1+K38s3f1JLq3F1ahZUojjdu/16v016jVq9Npoq3KbU34u3GuUsHfhD
 eU8z18ihF2p1gAAAA==
X-Change-ID: 20261230-ceph-security-xattr-wanted-a95dcf0a2f0f
To: Paul Moore <paul@paul-moore.com>, James Morris <jmorris@namei.org>, 
 "Serge E. Hallyn" <serge@hallyn.com>, 
 Stephen Smalley <stephen.smalley.work@gmail.com>, 
 Casey Schaufler <casey@schaufler-ca.com>, Ilya Dryomov <idryomov@gmail.com>, 
 Alex Markuze <amarkuze@redhat.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: =?utf-8?q?Ondrej_Mosn=C3=A1=C4=8Dek?= <omosnacek@gmail.com>, 
 =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>, 
 =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 ceph-devel@vger.kernel.org, linux-security-module@vger.kernel.org, 
 selinux@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, Zhipeng Li <qiuxinyidian@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864626; l=2095;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=O/CLpE9/U00wHuChttVh8yJ3TRLyiH2k2xcf01PO74Y=;
 b=5m8MuiT0xjH1mxEInwS+mJR61jQ/gn5+CttJug6th2rcX8PSxGGIWicU7ELZx4qFZPEvUqEMz
 8JbXkzwGJcFAKNFTXUUxvPDXg6NnlbJVf3wlNmUiYzAHCfBs672zh6L
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Ceph takes a set inode->i_security as "an enabled LSM reads an xattr of
the inode in d_instantiate()" and then avoids instantiating dentries in
readdir, as that getxattr could deadlock. Landlock, the BPF LSM and
IMA/EVM set i_security too, without reading an xattr there, so this hits
most kernels with an LSM enabled, and makes "ls -l" slow.

This was found with "ls -lta" on a directory that another client had just
filled, on Ceph 18.2.8: 34 seconds for 1200 files with Landlock enabled,
less than a second with v1, which makes the same decision as this version.

Patch 1 lets an LSM say that it reads inode xattrs in d_instantiate() and
adds a helper for filesystems to ask for it, patch 2 uses it in ceph.

An LSM that isn't in the tree and reads its own security xattr in
d_instantiate() has to set the new flag to stay covered by ceph's
workaround for the deadlock.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v2:
- Don't name SELinux and Smack in ceph: add a flag that the LSMs set and
  security_d_instantiate_xattr() to the LSM framework (Paul Moore).
  blob_sizes.lbs_xattr_count, as suggested, is also set by EVM and the
  BPF LSM, which don't read xattrs in d_instantiate().
- Mention IMA/EVM, measure again on ceph main.
- Link to v1: https://patch.msgid.link/20261230-ceph-security-xattr-wanted-v1-1-f121a04a4e47@clyso.com

---
Xiubo Li (2):
      lsm: tell filesystems if d_instantiate() reads inode xattrs
      ceph: don't treat every LSM as one that uses security xattrs

 fs/ceph/xattr.c            | 10 ++++++++--
 include/linux/lsm_hooks.h  |  2 ++
 include/linux/security.h   |  6 ++++++
 security/lsm.h             |  3 +++
 security/lsm_init.c        |  3 +++
 security/security.c        | 18 ++++++++++++++++++
 security/selinux/hooks.c   |  3 ++-
 security/smack/smack_lsm.c |  3 ++-
 8 files changed, 44 insertions(+), 4 deletions(-)
---
base-commit: bdf85c3de6e273e7b5b17d71076ffaaeeb61f16a
change-id: 20261230-ceph-security-xattr-wanted-a95dcf0a2f0f

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

