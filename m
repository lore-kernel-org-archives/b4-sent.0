From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH RFC net-next 0/4] tls, handshake: TLS 1.3 KeyUpdate for
 kernel TLS consumers
Date: Thu, 10 Dec 2026 14:11:27 -0500
Message-Id: <20261210-keyupdate-handshake-rfc-v1-0-42c927f5b26c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2oFmMIJuBT/ArbhIkxsbC7Ekq
 VRK/91Ul+c+zkIZKSDTqVko4R1yeMUKateQ7U18gIOrTNLKQYlqecBnGp0p4Fq73JsBnLxlJ/t
 OexF31Jrqe0zwYf6Zb3S9nLcsonDEXOj+H+Spe8KWzU/r+gXVaN2VjAAAAA==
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
 Martin Belanger <martin.nvme.dev@gmail.com>, netdev@vger.kernel.org, 
 kernel-tls-handshake@lists.linux.dev, linux-nvme@lists.infradead.org, 
 drbd-dev@lists.linbit.com, linux-crypto@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Martin Belanger <martin.belanger@dell.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796929889; l=6805;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=uzGIRKqZq/c6IEt/fYfx7BZXTJZczckKWk3mDzwjf6s=;
 b=ZFWXn4fgbulf+YY8U2aD+7eXkJpKr90eC3in1Cu0iSdkKSgMiToIxqLIC1MSyEPkscRUzE+a2
 V0IbEBEkBRlApkG/d7iYUJ1Y8d1IObzj5K0xLdY/qNsie7uergIGV93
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
  kTLS works as today: the new code costs one test per new TX record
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
   Attributes 5 and 6. Attribute 4 is left for the tag attribute of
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

NVMe/TCP host and target in one VM (virtme-ng), with tlshd, with the
record limit lowered to 200 for the test:

- AES-128-GCM and AES-256-GCM, with and without update_requested: about
  38 KeyUpdates sent and 36 received per run, data written and read
  back with O_DIRECT matches.
- ktls-utils 1.5.0 (no secrets): connects, no KeyUpdate, data matches.
- Built with TLS=y and TLS=m, and W=1 for net/tls and net/handshake.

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
   net/handshake. keyupdate_request is for tests only.

[1] https://lore.kernel.org/r/20261206233942.344522-1-christoph.boehmwalder@linbit.com
[2] https://lore.kernel.org/r/20261105-keyupdate-rfc-v6-0-99b695f9eb4f@gmail.com
[3] https://lore.kernel.org/r/20260917224355.2288021-1-rjethwani@purestorage.com
[4] https://lore.kernel.org/r/20261112-tls-session-tags-v2-0-a587a50de7fc@kernel.org
[5] https://lore.kernel.org/r/aw6-EhjhIh5TuHIt@krikkit

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
Martin Belanger (4):
      tls: move the key install out of do_tls_setsockopt_conf()
      tls: let an in-kernel handler process post-handshake messages
      handshake: pass the traffic secrets in the DONE command
      handshake: perform TLS 1.3 KeyUpdate

 Documentation/netlink/specs/handshake.yaml |  13 ++
 include/net/tls.h                          |  89 ++++++++++
 include/uapi/linux/handshake.h             |   2 +
 net/Kconfig                                |   2 +
 net/handshake/Makefile                     |   2 +-
 net/handshake/genl.c                       |   6 +-
 net/handshake/handshake.h                  |   2 +
 net/handshake/keyupdate.c                  | 263 +++++++++++++++++++++++++++++
 net/handshake/tlshd.c                      |  29 +++-
 net/tls/tls.h                              |   3 +
 net/tls/tls_main.c                         | 134 +++++++++------
 net/tls/tls_sw.c                           | 217 +++++++++++++++++++++++-
 12 files changed, 706 insertions(+), 56 deletions(-)
---
base-commit: 71a58f7ebc7cdd7a9aa4de60749280058e1044a7
change-id: 20261210-keyupdate-handshake-rfc-d24b5f22d955

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

