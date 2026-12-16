From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH RFC net-next v2 0/4] tls, handshake: TLS 1.3 KeyUpdate for
 kernel TLS consumers
Date: Wed, 16 Dec 2026 08:23:19 -0500
Message-Id: <20261216-keyupdate-handshake-rfc-v2-0-02e4ea588eca@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4VOSw6CMBC9Cpm1NXQCGFyZmHgAt4ZFaadQkU/aQ
 iCEu1vwAC7f/63gyBpycI1WsDQZZ/ouADxFIGvRVcSMChgwxowjj1lDyzgo4YkFWblaNMSslkx
 hUqYaUeVpCiE9WNJmPppf8Hzcd64jzzqaPRQ/gxvLN0m/9+9ybZzv7XJ8mfgR/Ds7cRazBGWOF
 52WmMlb1QrzOcu+hWLbti/uSXIW4QAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427403; l=9720;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=vVgo+220lSQSICSpJZmVeUZj5jC8GNp9zyDr8dKL2l0=;
 b=Zxf4Lbd9FvClRMsYSdSgS//VZqLGZMSxqp2qmwgaYHuov6b7ebVKIQFB7vBWAtuutb34D4dI0
 ob4FoaNWa1gDMXclNrDK2TUUFKSQdH8nVTKrIJIBBJIFmT3rC96uBm9
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

kTLS does not handle TLS 1.3 KeyUpdate. It never sends one, and when it
receives one it blocks the socket until user space installs the next
key. Kernel consumers whose handshake runs through net/handshake
(NVMe/TCP, NFS, and the DRBD 9 rework [1]) have no user space to do
that, so a KeyUpdate from the peer stops their connection. RFC 9846
section 5.5 also requires a key update before 2^24.5 records with
AES-GCM. A busy NVMe/TCP queue can reach that in minutes.

An earlier series [2] added socket options to kTLS for the traffic
secrets and did the KeyUpdate in net/tls. Following Sabrina's review
[5], this RFC moves the KeyUpdate logic to net/handshake and serves
kernel consumers only:

- tlshd passes the TLS 1.3 application traffic secrets in the DONE
  command. There are no new socket options. User space TLS libraries
  get nothing new.
- net/handshake keeps the secrets, parses and builds KeyUpdate
  messages, and derives the next keys with HKDF-Expand-Label.
- kTLS provides record-layer hooks (struct tls_handshake_ops).
  net/handshake registers them on the consumer's socket with
  tls_set_handshake_ops(). kTLS then hands received handshake records
  to the handler, sends the handler's KeyUpdate before the next data
  record, and installs the next key. Without a registered handler,
  kTLS works as today: the new code costs two tests per new TX record
  and one per received handshake record.

Why some code stays in net/tls
==============================

The KeyUpdate must go out between two records, before the next data
record, and the key must change right after it. That needs tx_lock,
the socket lock and static kTLS functions (tls_sw_sendmsg_locked(),
tls_encrypt_async_wait()). net/handshake is built in, and TLS can be a
module. So kTLS keeps the code that sends the record and installs the
key, and asks the handler only what to send and which key to use. kTLS
checks the record limit inline, without a call per record.

Device offload
==============

Patch 1 moves the key install out of do_tls_setsockopt_conf(). A key
from an in-kernel KeyUpdate then takes the same path as a key update
set with TLS_TX or TLS_RX. When TLS 1.3 device offload with rekey [3]
lands, it covers both. For now the handler attaches only to sockets
that use software crypto in both directions, not device offload
(encryption on the NIC).

Patches
=======

1. tls: move the key install out of do_tls_setsockopt_conf()
   No functional change.
2. tls: let an in-kernel handler process post-handshake messages
3. handshake: pass the traffic secrets in the DONE command
   Attributes 5 and 6. Attribute 4 is reserved for the tag attribute of
   the TLS session tags series [4], so the two series can merge in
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

- AES-128-GCM and AES-256-GCM, with and without update_requested: 38 to
  40 KeyUpdates per run. Each one sent was received, data written and
  read back with O_DIRECT matches, and the controller did not reconnect.
- ktls-utils 1.5.0 (no secrets): connects, no KeyUpdate, data matches.

Correction to the v1 cover letter: the v1 runs used a limit of 200
records. The peer then sent more than 8 KeyUpdates in one second, and
the rate limit of patch 4 ended the connection twice per run. NVMe/TCP
reconnected and repeated the I/O, so the data still matched. That is why
v1 reported 38 KeyUpdates sent and 36 received.

With a test module (not part of this series) that attaches the handler
to user space sockets, on the same kernel:

- AES-128-GCM, AES-256-GCM, AES-128-CCM and ChaCha20-Poly1305
- SM4 and wrong secret lengths are refused
- malformed KeyUpdates, KeyUpdate floods, zero-length handshake records
- nonblocking and blocking senders with full socket buffers
- TLS_TX and TLS_RX from another thread while senders sleep
- a KeyUpdate that is due on a reset connection

tools/testing/selftests/net/tls passes. Each patch builds without
warnings with W=1 for net/tls and net/handshake, with TLS=y and TLS=m.

Device offload is not tested: mainline offloads only TLS 1.2. With
[3], the shared key install path of patch 1 is untested, as I have no
TLS offload hardware.

Open points
===========

1. No KUnit tests yet for net/handshake/keyupdate.c (message parsing,
   HKDF test vectors). They will come with the first non-RFC version.
2. Only the first message of a received handshake record is checked.
   A KeyUpdate that follows another handshake message in the same
   record is not detected. The next record from the peer then fails
   to decrypt, kTLS sets a socket error (EBADMSG), and the consumer
   ends the connection. NVMe/TCP then reconnects with a new
   handshake, as it does today for any KeyUpdate. With this series,
   kTLS sends a KeyUpdate in a record of its own. The only other
   message a peer normally sends after the handshake is a
   NewSessionTicket, right after the handshake, long before a
   KeyUpdate is due. Mainline kTLS has the same limit in
   tls_check_pending_rekey(). Walking the message headers to the last
   message would remove it. I left this out of the RFC.
3. keyupdate_records and keyupdate_request are module parameters of
   net/handshake. keyupdate_request is for tests only and needs
   CONFIG_DEBUG_KERNEL.

[1] https://lore.kernel.org/r/20261211175147.688458-1-christoph.boehmwalder@linbit.com
[2] https://lore.kernel.org/r/20261105-keyupdate-rfc-v6-0-99b695f9eb4f@gmail.com
[3] https://lore.kernel.org/r/20260917224355.2288021-1-rjethwani@purestorage.com
[4] https://lore.kernel.org/r/20261211-tls-session-tags-v4-0-849356f6c73c@kernel.org
[5] https://lore.kernel.org/r/aw6-EhjhIh5TuHIt@krikkit

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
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
      tls: let an in-kernel handler process post-handshake messages
      handshake: pass the traffic secrets in the DONE command
      handshake: perform TLS 1.3 KeyUpdate

 Documentation/admin-guide/kernel-parameters.txt |  15 ++
 Documentation/netlink/specs/handshake.yaml      |  13 +
 include/net/tls.h                               |  94 +++++++
 include/uapi/linux/handshake.h                  |   2 +
 net/Kconfig                                     |   2 +
 net/handshake/Makefile                          |   2 +-
 net/handshake/genl.c                            |   6 +-
 net/handshake/handshake.h                       |   2 +
 net/handshake/keyupdate.c                       | 311 ++++++++++++++++++++++++
 net/handshake/netlink.c                         |  25 +-
 net/handshake/tlshd.c                           |  29 ++-
 net/tls/tls.h                                   |   2 +
 net/tls/tls_main.c                              | 123 ++++++----
 net/tls/tls_sw.c                                | 268 +++++++++++++++++++-
 14 files changed, 822 insertions(+), 72 deletions(-)
---
base-commit: 71a58f7ebc7cdd7a9aa4de60749280058e1044a7
change-id: 20261210-keyupdate-handshake-rfc-d24b5f22d955

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

