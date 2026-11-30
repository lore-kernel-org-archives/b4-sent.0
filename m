From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH RFC 0/2] block: rnull: Fix hole reads and discard coverage
Date: Mon, 30 Nov 2026 10:31:32 +0100
Message-Id: <20261130-fix-rnull-memory-backed-correctness-v1-0-ff16977610c0@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHRCDWsC/yWNwQ6CQAxEf8X0bBUQIXo18QO8Gg/dpcgqLKQFo
 iH8u4sc32TmzQTK4ljhvJlAeHTqWh8g3m7AVuSfjK4IDEmUZHF8iLB0HxQ/1DU23LTyRUP2zQX
 aVoRt71kVKS9OxzJLyeQMwdQJh9n/5Q636wUea6iDeYXN4l9qhpTRCHlbLVHDPWlHlvfr35jvU
 hSbwDz/AC2H6223AAAA
X-Change-ID: 20261130-fix-rnull-memory-backed-correctness-a7d95f64ab7e
To: Andreas Hindborg <a.hindborg@kernel.org>, Jens Axboe <axboe@kernel.dk>
Cc: Boqun Feng <boqun@kernel.org>, linux-block@vger.kernel.org, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796031096; l=1685;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=0wp5IwMQ/j+fsbxxhkueqaxwbkC5wsRw4eEVXcfn+YA=;
 b=HPnBwkIye5/kiWaIerDyMmJE72x2k/oW/NV92xUVFPie+C8Us6M2EMW4b94y1B2JPNKVqxC75
 xj3q7J2wbi1ATWOMPJm0yEKfyFKk+wkS1VdjRKtMMAXIH4Nr/1hBW8W
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This RFC is based on Andreas Hindborg's rnull-v7.4-rc2 feature
branch at 9c0fceca4feed. It targets the memory-backed driver
under development in that branch.

A read that starts in an unwritten backing page can return zeroes
for data in the next page. Stop the zero fill at the backing-page
boundary and look up the next page.

A configfs device can retain its backing storage across a logical
block size change. Track uncached occupancy in 512-byte sectors so
partial discards preserve data outside the discarded range and free
each page when its last occupied sector is discarded. Correct the
sector stride in the cached discard path as well.

The x86-64 QEMU/KVM checks covered reads across backing-page
boundaries, partial discards across adjacent pages, and reclamation
after discards. The checks included changes between 512-byte and
4 KiB logical blocks in both directions and a cached discard with
an unchanged block size.

---
OpenAI Codex assisted with coding and testing.

---
Peder Bergan (2):
      block: rnull: stop zero-filling at the backing page boundary
      block: rnull: track uncached discard coverage by sector

 drivers/block/rnull/disk_storage.rs      | 36 +++++++++++++++++++++--------
 drivers/block/rnull/disk_storage/page.rs | 16 +++++++++++++
 drivers/block/rnull/rnull.rs             | 39 ++++++++++++++++++--------------
 drivers/block/rnull/util.rs              |  7 ------
 4 files changed, 64 insertions(+), 34 deletions(-)
---
base-commit: 9c0fceca4feed5f1056f55abe9c7c70731402776
change-id: 20261130-fix-rnull-memory-backed-correctness-a7d95f64ab7e

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

