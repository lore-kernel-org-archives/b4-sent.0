From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH v2 0/4] btrfs: speed up defrag of files with many extents
Date: Mon, 21 Dec 2026 22:21:40 +0100
Message-Id: <20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGSYKWsC/3WOQQ6CMBBFr0K6dpQ2IMGV9zAsOu0UahBIi42Gc
 HdbcOPC5Zu8efkL8+QseXbJFuYoWG/HIYI4ZEx1cmgJrI7MRC7OXPAaJnIGcHbGgybjZAt7AUx
 RiVpQXhQaWXyfHBn72tK3Zmf/xDupOfWSgdIToJOD6tJpHl2Qvfann3qSktxZH4X3NjTwFP1uE
 vn/TYFDDmiwwpIqVZd0bR/S9kc1PlizrusHGkV2nv8AAAA=
X-Change-ID: 20261219-perf-btrfs-defrag-series-f47292e044db
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Qu Wenruo <wqu@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797888109; l=2729;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=dmYQDzYbRbni8Ux93VKlH+bhACp7idHhG25Qqn9nvqc=;
 b=4lAL/Au17rh7xjhfFooIo4Id/QPU9NVPqUVUBLYn/OzWJW72yb9Pt86V3P4MR6ixzO9gvzlpM
 ngy497RskNvCLbxfQdHdHjlubZq6PvPDc2GHSAJjwjU9XSAUX3H0ZW2
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series cut the time to run btrfs filesystem defragment on a
cached 32 MiB file by 49% with 4 KiB extents and 53% with 64 KiB
extents. Including a subsequent fsync, the time saved on those
files was 10% and 11% respectively.

                         Base       Patched    Time saved
  Cached,  4 KiB         3.05 ms     1.55 ms       49.1%
  Cached, 64 KiB         1.99 ms     0.94 ms       53.0%
  Cold,    4 KiB        21.96 ms    20.49 ms        6.7%
  Cold,   64 KiB         9.35 ms     8.23 ms       12.0%

Patch 1 skips the next extent lookup when the current extent can
extend the last target. Patch 2 reuses the result of a lookahead
on the next iteration of the same scan.

Patch 3 avoids walking overlapping readahead windows until the
first gap in the page cache. Patch 4 checks for ordered extents
once per target when all folios are ready. This helps when a
target spans several folios.

I compared the series with a7074f67f842 in two-vCPU KVM guests
using a virtio disk backed by NVMe with the host page cache
bypassed. I wrote alternating blocks in two passes separated by
fsync, dropped caches and read the file back for the cached runs.
The table shows command times before fsync, using geometric means
of per-boot medians from three trials per layout in 12 paired
rounds.

All 16 tests in the Btrfs defrag group and six related fstests
passed on the patched kernel. I also checked file contents after
concurrent writes, forced compression and decompression, partial
defrag and defrag with mixed folio sizes.

---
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

 fs/btrfs/defrag.c | 235 ++++++++++++++++++++++++++++++++++--------------------
 1 file changed, 150 insertions(+), 85 deletions(-)
---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261219-perf-btrfs-defrag-series-f47292e044db

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

