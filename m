From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH v3 0/4] btrfs: speed up defrag of files with many extents
Date: Mon, 28 Dec 2026 22:06:25 +0100
Message-Id: <20261228-perf-btrfs-defrag-series-v3-0-3e1332ffd9fa@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFHPMmsC/33Oyw7CIBAF0F8xrB0tiJK68j+MCx5Di+krUInG9
 N8F66IudHknd07ukwT0DgM5rp7EY3TB9V0Ku/WK6Fp2FYIzKRNWsANltIQBvQU1ehvAoPWyglk
 AywUrGRacG0XS++DRuvubPl/mHG7qinrMXm4oGRCUl52u82nsfZSNCdsvPZdyuXYhFR7voZFm9
 LOJFb83RQoFKKuE2qPQ5R5PVStds9F9S/KmyJYQ/QOxBElbCmq40Pygl9A0TS+H0TEySAEAAA=
 =
X-Change-ID: 20261219-perf-btrfs-defrag-series-f47292e044db
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Qu Wenruo <wqu@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798491992; l=2495;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=+Jjheqx1UHt5hzN7V7CLYxJ2s05CGlgulaE60S8y8Q8=;
 b=ZDcrWAFZ6LkOZxIUtOqcS7rVJh5qkgRnkD2x2qTJJHuyhsWSqlKZ0KkHLvRGret1S++/WXHz1
 zi05vEIcBncA7wev7uuop2phINyvtUbC9igg0MRSMenPx5KQfPkXVTU
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first two patches avoid repeated extent lookups when selecting
defrag targets. Patch 3 skips overlapping readahead windows on
cached data. Patch 4 checks for ordered extents once per target
when all its folios are ready.

In v2, readahead from one defrag ioctl could make the next range
look cached. With a 4 MiB readahead limit on a cold 32 MiB file,
only 13 of 128 successive 256 KiB requests reached page_cache_sync_ra().
In v3 all 128 did, as before patch 3. A single whole-file ioctl on
the cached file still triggered just one readahead call and no
block requests.

I timed whole-file defrag in v2, excluding fsync. The table shows
the geometric mean of 12 per-boot medians for each extent size.

                        Before patch 3    After patch 3
  Cached,  4 KiB             2.58 ms          1.69 ms
  Cached, 64 KiB             1.98 ms          1.06 ms
  Cold,    4 KiB            21.65 ms         21.30 ms
  Cold,   64 KiB             9.24 ms          9.40 ms

---
Changes in v3:
- Separate inline extent conversion from target extension in patch 1.
- Move the extent map comment to the lookup in patch 2.
- Skip the cache probe for nonzero offsets and disabled readahead
  in patch 3.
- Link to v2: https://patch.msgid.link/20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com

Changes in v2:
- Restore the early jump for compression in patch 1 and adapt the
  lookahead in patch 2 to the revised control flow.
- Use filemap_get_folio() in patch 3 and include timings against
  its parent.
- Explain the effect of large folios in patch 4 and include lookup
  counts for folios from 4 KiB to 2 MiB.
- Repeat the benchmarks on the revised series.

Thanks to Qu Wenruo for the review and the large folio test case.

Link to v1: https://patch.msgid.link/20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com

---
Peder Bergan (4):
      btrfs: defrag: skip the next extent lookup when extending a target
      btrfs: defrag: reuse the extent map from the lookahead
      btrfs: defrag: skip readahead until the first page cache gap
      btrfs: defrag: check ordered extents once for ready folios

 fs/btrfs/defrag.c | 231 ++++++++++++++++++++++++++++++++++--------------------
 1 file changed, 147 insertions(+), 84 deletions(-)
---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261219-perf-btrfs-defrag-series-f47292e044db

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

