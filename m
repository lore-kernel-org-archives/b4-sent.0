From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [meta-filesystems][PATCH 0/2] recipes: use https instead of git://
 and http:// in SRC_URI
Date: Thu, 10 Dec 2026 07:54:58 +0000
Message-Id: <20261210-https_meta-filesystems-v1-0-8ae63e0e278d@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANJaGmsC/13MQQ6CMBBG4auQWduElmhSr0KIwfZHxgiSzmAgh
 LtbdefyW7y3kSAxhM7FRgkvFn6OGfZQUOjb8QbDMZtc6U7Wld70qpNcBmhrOn5AVlEMYrytfIj
 HCjF6yvGU0PHyHdfNzzJf7wj6udX/fUP7/ga6IO+hjAAAAA==
X-Change-ID: 20261209-https_meta-filesystems-9139cd53edd9
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889302; l=1241;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=k9OgVunfDNQrBBbevb/JEXRwRs3pXmOie2vdAuxkaKI=;
 b=XmQMcQHvH/xBRq+BPpnFQvem6ahH01noq+vdYE2EBXfsSQlXc4Q9KvRbrTuSm/5v5vysJhxkT
 u6RNw41H27OBVC7Lg15zQ5qyh6Vo56PQ5i4UTyTaYBNuqxfNy09dbUn
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Fetch from https instead where the
upstream host serves it. Each recipe was verified with 'bitbake -c
fetch' from an empty DL_DIR. Recipes whose hosts do not serve https
are left unchanged.

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Daniel Turull (2):
      recipes: use https for SRC_URI
      smbnetfs: use https for SRC_URI

 meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb         | 2 +-
 meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb | 2 +-
 meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb   | 2 +-
 meta-filesystems/recipes-filesystems/smbnetfs/smbnetfs_git.bb        | 2 +-
 meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb            | 2 +-
 meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb       | 2 +-
 meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb       | 2 +-
 7 files changed, 7 insertions(+), 7 deletions(-)
---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-filesystems-9139cd53edd9

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

