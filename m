From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH RFC v2 0/2] block: rnull: Fix hole reads and uncached
 discard coverage
Date: Mon, 30 Nov 2026 12:04:46 +0100
Message-Id: <20261130-fix-rnull-memory-backed-correctness-v2-0-250755ece813@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAE5YDWsC/5WOwU7DQAxEf6XyGZdsKFmVExISH8AV9eB1nGYhu
 6nsNAJV+Xc26RdwnNHMvLmBiUYxeNndQGWOFsdcRP2wA+4pnwVjWzTUVd0491RhF39Q83UYMEk
 a9RcD8be0yKOq8JTFDMm3x+euOVDwAmXpolJqG+UTPt7f4HQ37Rq+SmfdX2OBTDAoZe5XK8lEd
 iGWxztv9vsDKtdrtI82Ffh2e3bb7r8ezg5LsHPN0fvGVVy9nhPFYc9jgtOyLH9pHIMeGAEAAA=
 =
X-Change-ID: 20261130-fix-rnull-memory-backed-correctness-a7d95f64ab7e
To: Andreas Hindborg <a.hindborg@kernel.org>, Jens Axboe <axboe@kernel.dk>
Cc: Boqun Feng <boqun@kernel.org>, linux-block@vger.kernel.org, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796036695; l=1534;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=X1fD7TBGLI8TyzzF/Xe2vK1oaFhZOi3CENFvRVqg7NU=;
 b=lMCTKjl5besbZbVtxkCg33621nnn7oE47plY+c62E9n8zmcRu7Jcz11SjhRdVrK65MNY6v5Jx
 ZYdxzBL7ABvCdm1X3Il5UjQmkv2oseN+M+Euy0yNmtolFG2kb2cv62Q
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This RFC is based on Andreas Hindborg's rnull-v7.4-rc2 feature
branch at 9c0fceca4feed.

A read that starts in an unwritten backing page can return zeroes
for data in the next page. Stop the zero fill at the backing-page
boundary and look up the next page.

A configfs device can retain its backing storage across a logical
block size change. Track uncached occupancy in 512-byte sectors so
partial discards preserve data outside the discarded range and free
each page when its last occupied sector is discarded.

---
OpenAI Codex assisted with coding and testing.

---
Changes in v2:
- Drop the cached discard stride change from patch 2 after Sashiko
  pointed out the mismatch with cached occupancy tracking. Patch 2
  now addresses uncached discard coverage only.
- v1: https://lore.kernel.org/rust-for-linux/20261130-fix-rnull-memory-backed-correctness-v1-0-ff16977610c0@gmail.com/

---
Peder Bergan (2):
      block: rnull: stop zero-filling at the backing page boundary
      block: rnull: track uncached discard coverage by sector

 drivers/block/rnull/disk_storage.rs      | 40 +++++++++++++++++++++++++-------
 drivers/block/rnull/disk_storage/page.rs | 16 +++++++++++++
 drivers/block/rnull/rnull.rs             | 39 +++++++++++++++++--------------
 3 files changed, 69 insertions(+), 26 deletions(-)
---
base-commit: 9c0fceca4feed5f1056f55abe9c7c70731402776
change-id: 20261130-fix-rnull-memory-backed-correctness-a7d95f64ab7e

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

