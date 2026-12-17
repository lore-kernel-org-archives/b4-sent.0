From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH RFC net-next v3 0/4] tls, handshake: TLS 1.3 KeyUpdate for
 kernel TLS consumers
Date: Thu, 17 Dec 2026 08:28:24 -0500
Message-Id: <20261217-keyupdate-handshake-rfc-v3-0-e45efc101fde@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOzQ6CMBCEX4X0bA2sFNGTiYkP4NV4KO0CFflJW
 xoI4d0teOFiPM7OzjczEYNaoSHnYCIanTKqbbw47AIiSt4USJX0mkAISQRRSCsc+05yi9Tb0pS
 8QqpzQSXEGcsB5Ikx4tOdxlwNK/lB7rfrcmvQ0gYHS57fB9NnLxR24S92qYxt9bhucdEa/FvrI
 hrSGMQJjjnLIBGXoubqvRdtvbY42HKS3xzwnBAwRs7SFAXfcuZ5/gDI5ZI1KQEAAA==
X-Change-ID: 20261210-keyupdate-handshake-rfc-d24b5f22d955
To: Sabrina Dubroca <sd@queasysnail.net>, 
 John Fastabend <john.fastabend@gmail.com>, Jakub Kicinski <kuba@kernel.org>, 
 Chuck Lever <cel@kernel.org>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Willem de Bruijn <willemb@google.com>, 
 Donald Hunter <donald.hunter@gmail.com>, 
 =?utf-8?q?Asbj=C3=B8rn_Sloth_T=C3=B8nnesen?= <ast@fiberby.net>, 
 Hannes Reinecke <hare@kernel.org>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Eric Biggers <ebiggers@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Ard Biesheuvel <ardb@kernel.org>, Herbert Xu <herbert@gondor.apana.org.au>, 
 Alistair Francis <alistair.francis@wdc.com>, 
 David Laight <david.laight.linux@gmail.com>, 
 Martin Belanger <martin.nvme.dev@gmail.com>, netdev@vger.kernel.org, 
 kernel-tls-handshake@lists.linux.dev, linux-nvme@lists.infradead.org, 
 linux-crypto@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Belanger <martin.belanger@dell.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514132; l=11031;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=qTEHHirYM+Pe64dtr9ZFfYjv5xjsUuwBU3jodxDSmiA=;
 b=y3T47rUEOTts+2s/WJTy1Kc/nLbRunZ57fBbpzI8/pbCqKPZd3h5CVHDsAlXeKnOTDBkYQH4L
 +SAqcp6uxDXDxuekQb+w8PxKhMWUveCd5eSJ4p3/bZMMJFq1nbs9DYb
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

kTLS does not handle TLS 1.3 KeyUpdate. It never sends one, and when it
receives one it blocks the socket until user space installs the next
key. Kernel consumers whose handshake runs through net/handshake
(NVMe/TCP, SunRPC for NFS, and the DRBD 9 rework [1]) have no user
space to do that, so a KeyUpdate from the peer stops their connection.
RFC 9846 section 5.5 also requires a key update before 2^24.5 records
with AES-GCM. A busy NVMe/TCP queue can reach that in minutes.

v3 is a redesign that follows Sabrina's comments on v1 [4]. Please skip
v2.

Design
======

- tlshd passes the TLS 1.3 application traffic secrets in the DONE
  command. There are no new socket options. User space TLS libraries
  get nothing new.
- net/handshake does the whole rekey: it keeps the secrets, parses and
  builds KeyUpdate messages, derives the next keys, and decides when to
  send.
- kTLS only calls rx_record() for a received handshake record, and
  tx_record() when the TX key reaches its record limit. Both calls run
  under the locks kTLS already holds. kTLS passes two functions to them:
  send a KeyUpdate and install the next TX key, and install the next RX
  key.

Patch 1 is only a refactor: it turns existing code into a function that
can be called from more than one place. Not counting patch 1, net/tls
and include/net/tls.h grow by 95 lines of code. In v2 it was 226.

Alternatives
============

- Plain calls instead of function pointers. NET_HANDSHAKE is a bool and
  TLS can be a module, so net/handshake cannot call exported kTLS
  functions. NET_HANDSHAKE could become a tristate, but with SUNRPC=y
  and TLS=m it must still be built in.
- The consumer does the rekey with the existing interface (read the
  KeyUpdate, set TLS_RX; send a KeyUpdate, set TLS_TX). Each consumer
  would need this code, and would have to keep its other senders out
  between the KeyUpdate and the new key. Here it exists once, under
  locks that already exist.

Peers without KeyUpdate support
===============================

The RFC requires every peer to handle a KeyUpdate. Linux without this
series does not. TLS has no way to ask the peer. Today such a connection
runs past the AES-GCM limit. With this series on one side only, the
connection stops at the first KeyUpdate. Tested with NVMe/TCP and a
lowered record limit:

- new host, old Linux target: the target drops the KeyUpdate and makes
  no more progress. The host recovers after the I/O timeout (30 s) and the
  reconnect delay (10 s).
- old host, new Linux target: the host detects the KeyUpdate and
  reconnects after 10 s.

The data was correct in both cases. This can happen every 2^24 records
per queue, so I think there must be a way to only answer KeyUpdates and
not start one. It could be a setting of tlshd, passed in the DONE
command. Chuck, Hannes: do you agree, and what should be the default?

Device offload
==============

Patch 1 moves the key install out of do_tls_setsockopt_conf(). A key
from an in-kernel KeyUpdate then takes the same path as a key update
set with TLS_TX or TLS_RX. For now the handler attaches only to sockets
that use software crypto in both directions. Other sockets get no
KeyUpdate. When TLS 1.3 device offload with rekey [2] lands,
tls_device_sendmsg() needs the same call.

Patches
=======

1. tls: move the key install out of do_tls_setsockopt_conf()
   The code moves to a new function, tls_install_crypto_info(), so that
   the in-kernel rekey can call it too. No functional change.
2. tls: let an in-kernel handler perform KeyUpdate
3. handshake: pass the traffic secrets in the DONE command
   Attributes 5 and 6. Attribute 4 is reserved for the tag attribute of
   the TLS session tags series [3], so the two series can merge in
   either order.
4. handshake: perform TLS 1.3 KeyUpdate

The matching tlshd change (about 40 lines) reads the secrets from
GnuTLS and adds them to the DONE command. I will post it to
kernel-tls-handshake once the interface is settled. tlshd detects
support from the policy of the DONE command. An older tlshd sends no
secrets, and the socket works as today.

Tool use
========

I developed this series with the help of an LLM coding assistant. It
drafted code, tests and changelogs, and helped with analysis of the
kTLS and net/handshake sources and of the RFCs. I reviewed, edited and
tested all of it, and I am responsible for the content.

Testing
=======

NVMe/TCP host and target in one VM (virtme-ng), with tlshd, on a kernel
with KASAN and lockdep, with the record limit lowered to 3000:

- AES-128-GCM and AES-256-GCM: 38 KeyUpdates per run. Each one sent was
  received, data written and read back with O_DIRECT matches, and the
  controller did not reconnect.

With a test module (not part of this series) that attaches the handler
to user space sockets, on the same kernel:

- AES-128-GCM, AES-256-GCM, AES-128-CCM and ChaCha20-Poly1305, KeyUpdate
  in both directions, with and without update_requested
- secrets that do not match the installed keys, wrong secret lengths,
  and SM4 are refused
- malformed KeyUpdates, KeyUpdate floods, zero-length handshake records
- nonblocking and blocking senders with full socket buffers, and a
  KeyUpdate from the peer while the sender sleeps
- TLS_TX and TLS_RX from another thread while senders sleep
- a KeyUpdate that is due on a reset connection

tools/testing/selftests/net/tls passes. Each patch builds without
warnings with W=1 for net/tls and net/handshake, with TLS=y and TLS=m.

Speed, net-next against this design, 9 runs each, no debug options: no
difference above 0.5% for NVMe/TCP (4k random I/O, 128k writes), and
none outside the noise for the CPU time per record of a kTLS sender.
I measured a version before the last cleanup. The code that runs for
each record is the same.

Only NVMe/TCP is tested. The handler attaches for every consumer of
net/handshake, so SunRPC (NFS) gets it too. Device offload is not
tested, as I have no TLS offload hardware.

Open points
===========

1. A way to only answer KeyUpdates, see above.
2. No KUnit tests yet for net/handshake/keyupdate.c (message parsing,
   HKDF test vectors). They will come with the first non-RFC version.
3. Only the first message of a received handshake record is checked, as
   in mainline. A KeyUpdate behind another message in the same record,
   or split over two records, ends the connection. kTLS sends a
   KeyUpdate in a record of its own.
4. No TLS alert is sent for a malformed KeyUpdate. kTLS does not send
   one for a decrypt error either.
5. The module parameter keyupdate_records is meant for tests.

[1] https://lore.kernel.org/r/20261211175147.688458-1-christoph.boehmwalder@linbit.com
[2] https://lore.kernel.org/r/20260917224355.2288021-1-rjethwani@purestorage.com
[3] https://lore.kernel.org/r/20261211-tls-session-tags-v4-0-849356f6c73c@kernel.org
[4] https://lore.kernel.org/r/ayLDQy1TI9W8IYS3@krikkit

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
Changes in v3:
- net/handshake does the whole rekey. kTLS only calls rx_record() and
  tx_record() and passes two functions for the record layer (Sabrina)
- Patch 2: a consumed KeyUpdate no longer counts as an empty record.
  The limit of 8 KeyUpdates per second already stops a flood
- Patch 4: check that the secrets match the installed keys
- Patch 4: install keys with memalloc_noio_save()
- Patch 4: drop keyupdate_request and the limit of 2^48 KeyUpdates,
  which cannot be reached
- Hannes's comments on patch 2 of v2: the code they are about is gone
- Dropped Hannes's Reviewed-by on patch 4, as most of it changed
- Cover letter: peers without KeyUpdate support, alternatives
- Link to v2: https://patch.msgid.link/20261216-keyupdate-handshake-rfc-v2-0-02e4ea588eca@gmail.com

Changes in v2:
- Patch 1: drop the 'update' argument, NULL means the first key; set
  tx_conf and rx_conf inside the branches (David Laight)
- Patch 2: TLS_TX and TLS_RX return -EBUSY while a handler is attached.
  This fixes the NULL pointer dereference when the handler is removed
  while a KeyUpdate is sent (Sashiko). In my reply to v1 I said that v2
  would take tx_lock instead. That can deadlock user space: a thread
  that installs the RX key would wait for a sender that sleeps with
  tx_lock held, because the peer does not read either.
- Patch 2: count consumed records toward the empty record limit; move
  the TX state to struct tls_sw_context_tx; end the connection on a
  tx_record() error, when TCP did not accept the KeyUpdate, and on a
  zero-length handshake record; release the handler under the socket
  lock (Sashiko)
- Patch 2: keep an update_requested that arrives while a KeyUpdate is
  sent
- Patch 2: not changed: a failed tls_rx_handshake() leaves the record
  queued, like a failed decrypt does today
- Patch 2: dropped Hannes's Reviewed-by because of these changes
- Patch 3: clear the secrets in the netlink message; explain attribute 4
  (Sashiko)
- Patch 4: check the secret length against the cipher (Hannes, Sashiko);
  initialize next[] (Hannes)
- Patch 4: refuse SM4; record limit of 2^23 - 1 for AES-128-CCM; 64-bit
  jiffies for the rate limit; document the module parameters;
  keyupdate_request needs CONFIG_DEBUG_KERNEL; set 'asked' only after
  the KeyUpdate was sent (Sashiko)
- Patch 4: keyupdate_records can only lower the limit of the cipher
- Cover letter: correct the v1 test results
- Link to v1: https://patch.msgid.link/20261210-keyupdate-handshake-rfc-v1-0-42c927f5b26c@gmail.com

---
Martin Belanger (4):
      tls: move the key install out of do_tls_setsockopt_conf()
      tls: let an in-kernel handler perform KeyUpdate
      handshake: pass the traffic secrets in the DONE command
      handshake: perform TLS 1.3 KeyUpdate

 Documentation/admin-guide/kernel-parameters.txt |   9 +
 Documentation/netlink/specs/handshake.yaml      |  13 +
 include/net/tls.h                               |  54 ++++
 include/uapi/linux/handshake.h                  |   2 +
 net/Kconfig                                     |   3 +
 net/handshake/Makefile                          |   2 +-
 net/handshake/genl.c                            |   6 +-
 net/handshake/handshake.h                       |   2 +
 net/handshake/keyupdate.c                       | 391 ++++++++++++++++++++++++
 net/handshake/netlink.c                         |  25 +-
 net/handshake/tlshd.c                           |  29 +-
 net/tls/tls.h                                   |   2 +
 net/tls/tls_main.c                              | 123 ++++----
 net/tls/tls_sw.c                                | 108 ++++++-
 14 files changed, 706 insertions(+), 63 deletions(-)
---
base-commit: b7b7a42a794cd3db87b993dd6ae806271a039263
change-id: 20261210-keyupdate-handshake-rfc-d24b5f22d955

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

