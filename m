From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH 0/4] btrfs: speed up defrag of files with many extents
Date: Sun, 20 Dec 2026 09:25:48 +0100
Message-Id: <20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAyRJ2sC/1WMywrCMBBFf6XM2sEmBKX+irjIY9JGJC0zsQil/
 25iVy7P5dyzgRAnErh1GzCtSdKcK6hTB36yeSRMoTLoXl+UVgMuxBFd4SgYKLId8ShgNFc9aOq
 NCQ7qfWGK6fNL3x8Hy9s9yZfWa4azQujYZj+1qcy82leQ81+9SbDvX7CG1rCpAAAA
X-Change-ID: 20261219-perf-btrfs-defrag-series-f47292e044db
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755328; l=2558;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=4xL4alBm/96KsdLiVrvbWPINtK22Oqj7MsW1KBupiFk=;
 b=qoGpPb3t4FIGg4G0yMXwRTmNvwapHPpqBvCy1jfFjM4g1PlRjNRdzy+5/QeVZWngRhL4adt89
 4kBMQprlVZeCHKYL9bYIAjxs8X2xFOZ/4CPZxN2/g1+8DVJ9yS3HKwj
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series cut the time to run btrfs filesystem defragment on a
cached 32 MiB file by 48% with 4 KiB extents and 53% with 64 KiB
extents. With a cold cache, the command took about 6% less time
on both layouts.

                          Mainline     Patched    Time saved
  Cached,  4 KiB extents   3.09 ms     1.62 ms       47.8%
  Cached, 64 KiB extents   2.06 ms     0.97 ms       52.9%
  Cold,    4 KiB extents  22.59 ms    21.25 ms        5.9%
  Cold,   64 KiB extents   9.46 ms     8.93 ms        5.6%

I also timed the command through a subsequent fsync of the file.
On the cached files, the median time saved across paired runs was
11.3% with 4 KiB extents and 6.3% with 64 KiB extents.

Defrag looks ahead to the next extent when choosing a target.
Patch 1 skips that lookup when the current extent already extends
the previous target. Patch 2 reuses the extent map from a lookahead
on the next iteration of the same scan.

Patch 3 skips readahead until it finds a gap in the page cache.
From then on, even a cached target can advance the readahead window
while defrag processes the current range.

Patch 4 checks for ordered extents once across the locked range
when all folios are ready. If a folio is missing or busy, or the
range lock fails, defrag falls back to the per-folio checks.

I compared the series with mainline 1e61db4fe7c3 in two-vCPU KVM
guests using a virtio disk backed by NVMe with the host page cache
bypassed. I wrote alternating blocks in two passes separated by
fsync, dropped caches and read the file back for the cached runs.
The table shows geometric means of the per-boot medians from three
trials per layout in each of 12 paired rounds.

All 16 tests in the Btrfs defrag group and six related fstests
passed on both mainline and the patched kernel. I also checked
file contents after defrag with concurrent writes, compression,
partial ranges and mixed folio sizes.

---
Peder Bergan (4):
      btrfs: defrag: skip the next extent lookup when extending a target
      btrfs: defrag: reuse the extent map from the lookahead
      btrfs: defrag: skip readahead until the first page cache gap
      btrfs: defrag: check ordered extents once for ready folios

 fs/btrfs/defrag.c | 259 ++++++++++++++++++++++++++++++++----------------------
 1 file changed, 155 insertions(+), 104 deletions(-)
---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261219-perf-btrfs-defrag-series-f47292e044db

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

