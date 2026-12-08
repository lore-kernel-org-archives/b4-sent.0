From: Bernd Schubert <bernd@bsbernd.com>
Subject: [PATCH 0/9] fuse: {io-uring} Fixes for 7.5
Date: Tue, 08 Dec 2026 01:26:31 +0100
Message-Id: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrB2IwTajV5EuNJ2040IlY4og3
 t1olx+8/+2gHIUV2mKHyD9RmaeMqizAf/vpwyjvbLDGPitrCENSxiAbK4Y5osMHusYS+XqgQB5
 yuES+B7nrXn9rGkb26/UEx3ECrmAWBXYAAAA=
X-Change-ID: 20261208-fuse-fixes-for-7-5-79288c4b8f8c
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, Lee Seong Hyeon <ihopenre@gmail.com>, 
 stable@vger.kernel.org, Justin Oberdorf <joberdorf@ddn.com>, 
 minki Jung <minki@luxferre.cc>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=1774; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=Oe/D+QePRWQQIDtQiBgKTICDvWm8l8UyxWf9ATMcIy4=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/fZbdj1bsv11i7bAoqfbltZPn87x9Sm/WvTP+Uxps
 4OEp4Uc6ChlYRDjYJAVU2TpkthjO+Ufn6za1/XXYeawMoEMYeDiFICJXFjByLD3VUTXWWmF95mV
 c2Z5z+BuZBLvj7085cLNdwZHdzyOK0xgZGj57dK3Yu4mf/a9PUHLWBP3nBGS+BOz//1sFh7L5zH
 6LIwA
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is a collection of fixes from others and also from myself about
fuse-io-uring issues and also adds self-tests.

Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
Bernd Schubert (5):
      fuse-uring: run commands issued without uring_lock from task work
      selftests/fuse: test an abort while a request send is queued
      selftests/fuse: test a zero-copy commit from another ring
      fuse: {io-uring} End zero-copy requests on buffer release
      fuse-uring: reject a commit that arrives before the fetch cmd completed

Justin Oberdorf (1):
      fuse: io-uring: end the request of a pending send on abort

Lee Seong Hyeon (2):
      fuse: ignore max_background updates on an aborted connection
      fuse-uring: detach a cmd from its entry before completing it

minki Jung (1):
      fuse: reject cross-ring commits for zero-copy queues

 fs/fuse/dev.c                                      |   9 +
 fs/fuse/dev_uring.c                                | 179 ++++++++-
 fs/fuse/dev_uring_i.h                              |  17 +-
 fs/fuse/fuse_dev_i.h                               |   6 +
 .../testing/selftests/filesystems/fuse/.gitignore  |   1 +
 tools/testing/selftests/filesystems/fuse/Makefile  |   3 +
 .../selftests/filesystems/fuse/fuse_uring_common.c | 438 +++++++++++++++++++++
 .../selftests/filesystems/fuse/fuse_uring_common.h |  57 +++
 .../selftests/filesystems/fuse/fuse_uring_test.c   | 142 +++++++
 9 files changed, 834 insertions(+), 18 deletions(-)
---
base-commit: d14d00a5fea1ee2540be6a2238314b7ba1e41f86
base-tree: git://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git master
change-id: 20261208-fuse-fixes-for-7-5-79288c4b8f8c

Best regards,
--  
Bernd Schubert <bernd@bsbernd.com>

