From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH 0/2] NFSv4: keep TLS mounts separate from other mounts
Date: Fri, 01 Jan 2027 19:39:36 +0000
Message-Id: <20270101-nfs-xprtsec-merge-v1-0-fbbeaa262370@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQqDMBCE4avIPhtIgkX0KsUHjaOuYJRdWwTx7
 qb18YOZ/ySFMJTq7CTBl5XXmODyjMLUxhGG+2Ty1pfWWWfioObYZFcEs0DS4NW7YFG2VdF5Sr9
 NMPDxb76bx/rpZoT9F6LrugHW5klBdQAAAA==
X-Change-ID: 20270101-nfs-xprtsec-merge-5d1c0e7a94b2
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: Benjamin Coddington <bcodding@hammerspace.com>, 
 Chuck Lever <cel@kernel.org>, linux-nfs@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798832388; l=2612;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=sSG0j5IOM67HQqNJ13fTzQAF3ORJvkoAqA0uR3J2ruU=;
 b=0RJjCaEvOrp8J+n+KrntS+PtPl6BYMfJNGJQ0k9Vmerc2h6s1+45GZo0ULFUNOtoSohf3xEsB
 16YQJyO4eNQCxNSYfaQVb5vQWxrdyD+nIE9K3CY11dzhfg8NNsk8g3N
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Trunking discovery ignores transport security. If a server already has a
plain NFSv4 mount, a later mount of it with xprtsec=tls or xprtsec=mtls
succeeds, but runs over the plain connection without encryption.

- Patch 1 gives TLS mounts their own client owner string, so the server
  gives them their own lease.
- Patch 2 makes the trunking code compare the transport security too.
  Without it, two xprtsec=mtls mounts with different certificates share
  the identity of the first.

Tested with a Linux server on mainline (arm64) and on the Ubuntu 7.0
kernel (x86_64), by capturing the traffic:

- Before: file data is readable on the wire in every run.
- After: it is not, for tls and mtls, NFSv4.2 and NFSv4.0. Patch 1 alone
  is enough for this.
- Locks on a plain and a TLS mount survive a server restart.
- With 60 mounts of one server, every second one with xprtsec=tls, all 30
  TLS mounts now use TLS. Before, none did. There is one more connection,
  and mounting takes the same time.

Two things change for users:

- A plain and a TLS mount of the same export no longer share a superblock.
  Each has its own cache, as with nosharecache, so a file created or
  removed through one may take a few seconds to show in the other.
- If a client crashes while holding locks on a TLS mount, and then goes from
  a kernel without this change to one with it, or back, the old locks stay
  until the lease expires. This took 73 s with a 90 s lease. A clean
  unmount avoids it.

NFSv4.0 and the case with two certificates were tested on mainline only.

Not tested: servers other than Linux, pNFS, migration, and Kerberos.

Patch 2 makes the second of two mounts with different certificates fail
with -EPERM. Please say if you would prefer a separate owner string for
each certificate, so that both work.

I found these bugs and wrote the patches and this text with an AI
assistant (Claude). I have a reproducer and can send it to you
privately.

---
James Sawyer (2):
      NFSv4: Give TLS mounts their own lease
      NFSv4: Do not merge clients with different transport security

 fs/nfs/client.c      | 10 +---------
 fs/nfs/internal.h    | 11 +++++++++++
 fs/nfs/nfs40client.c |  8 ++++++++
 fs/nfs/nfs4client.c  | 11 +++++++++++
 fs/nfs/nfs4proc.c    | 37 ++++++++++++++++++++++++++++---------
 fs/nfs/nfs4state.c   |  1 +
 6 files changed, 60 insertions(+), 18 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-nfs-xprtsec-merge-5d1c0e7a94b2

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

