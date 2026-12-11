From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 22:19:31 +0000
Message-Id: <20261211-jammy-2026-72472-v1-0-5990bc21193a@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPN2HGsC/yWMyw6CMBBFf4XM2knoBEH8FcOij0FKpDUdNBrCv
 9vi8pzcezYQTp4FrtUGid9efAwZ1KkCO+lwZ/QuM1BNrSKlcNbL8sWC2FHTEfajO1PdX7hRDPn
 2TDz6z5G8DX+Wl5nZrqVTFkYLo0k62Kko4eDWGB9YPOz7D/5R6g6UAAAA
X-Change-ID: 20261211-jammy-2026-72472-9fd52098e41e
Subject: [SRU][Jammy][PATCH 0/2] CVE-2026-72472
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797027571; l=1483;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=h0KF5nWPiT3mGSEtAQinyE2IC19NcFwk5iZvD2HF3DA=;
 b=CSzMTpT89siVMsUYgQ+c3VMG3gWkhppUzBGPn2nYEF4k802lsud28hRrCFh7a4uAenHksHCoJ
 Zj+JiNkt9RPD59UGZQgZfqwb/dRCYQLkC354EIZYi0jGSKP+V2cdUFi
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CVE-2026-72472

[Impact]
NFSv4 delegation recall traverses inode lock lists while dropping the
file-lock spinlock for RPC calls. A concurrent local lock-list change can
invalidate the traversal.

[Fix]
Pick the upstream session-drain prerequisite, then hold the inode
semaphore across both lock lists during recall and move local lock-list
updates out of the RPC completion callbacks.

[Test Plan]
Both allmodconfig trees built delegation.o, nfs4proc.o and nfs4state.o
with W=1 and matching diagnostics, then built bzImage. Both KVM guests
enabled NFSv4.1, registered the NFSv4 client and powered down. Runtime
coverage stopped at registration. Delegation recall and state recovery
require an NFSv4 integration setup.

[Where problems could occur]
The changes affect NFSv4 OPEN recovery, delegation recall, and POSIX and
flock lock operations. Regressions could appear as blocked lock calls or
failed state recovery after a server restart.

---
Trond Myklebust (1):
      NFSv4: nfs4_do_open() is incorrectly triggering state recovery

Yang Erkun (1):
      nfs: use nfsi->rwsem to protect traversal of the file lock list

 fs/nfs/delegation.c     | 13 ++++++++-----
 fs/nfs/nfs4_fs.h        |  1 -
 fs/nfs/nfs4proc.c       | 29 ++++++++++++-----------------
 fs/nfs/nfs4state.c      | 12 +++++++-----
 include/linux/nfs_xdr.h |  1 -
 5 files changed, 27 insertions(+), 29 deletions(-)
---
base-commit: 29d6deffc4ca6f73143cae15da680259895be0d6
