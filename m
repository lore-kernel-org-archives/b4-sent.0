From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH 0/3] btrfs: send: avoid repeated clone source lookups
Date: Sun, 20 Dec 2026 12:30:54 +0100
Message-Id: <20261220-perf-btrfs-send-clone-source-v1-0-471cfc8a64a4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAG68J2sC/03MQQ6CQAyF4auQrm2EwTjBqxgXM0ORGiykBWNCu
 LuMblz+Ly/fCkbKZHApVlB6sfEoe1SHAlIf5E7I7d7gSneuXNXgRNphnLUzNJIW0zAKoY2LJsI
 21b4Mzcn72sNOTEodv7/89fZrW+KD0pzN/IjBCKMGSX2ech7/9GdgGVgItu0DAQ1MUKsAAAA=
X-Change-ID: 20261219-perf-btrfs-send-clone-source-dc370a947737
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797766259; l=3016;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=FAA1ecoe6rPtHoHndLmLTeMfpymo5einVqXRZCwYy4U=;
 b=goQNcHhlOa9OMeNfDTFobHnCgzU5ZJ1gXrqJ14r9zM84aY7xOFyULN0zXJYvBbXauVHR8weVV
 NQ1tZ8h+QJmDxXos9l6D5lpmu/t/WECaiWX1dT623MHoAe8QaSOKRfZ
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series cut the time to send a fragmented file with one matching
clone source by 55% with warm caches and 50% with cold caches. With
2048 sources and the match last in root ID order, the warm send took
45 ms instead of 77 ms. These times include fsync of the output file.

                                      Mainline   Patched   Time saved
  One source, warm                    50.56 ms   22.92 ms      54.7%
  One source, cold                    57.57 ms   29.03 ms      49.6%
  2048 sources, match last, warm      77.30 ms   44.62 ms      42.3%
  2048 sources, match last, cold     353.67 ms  317.72 ms      10.2%
  Clones within the send root, warm   65.81 ms   46.71 ms      29.0%

A file can share thousands of extents with a single inode. For each
extent, send resets the candidates in all clone roots, walks the
backrefs and scans the roots for the best match. Even with just one
source, send repeatedly looks up the same inode and path and often
searches the same leaf for consecutive file extent items.

Patch 1 picks the best source during the backref walk.

Patch 2 keeps the last source inode's size and generation and reuses
the path for external sources. Within the send root we still resolve
the path for each clone to account for renames on the receiver.

Patch 3 keeps one private copy of the source leaf per send and uses
the next slot if its key matches exactly. Otherwise we search the
tree as before.

I wrote 4096 runs of 8 KiB separated by 4 KiB holes. For incremental
sends I used an empty parent and either one or 2048 explicit clone
sources (-c). One source shared all the data. For the last row I
sent a full snapshot containing the file and a reflink of it, with
no external sources.

Both kernels issued 4109 clones in the full send. In a separate
profile of that workload, calls to get_inode_info() fell from 8231
to 14 and calls to btrfs_clone_extent_buffer() from 12393 to 88.

I ran btrfs send in a two-vCPU KVM guest with input and output on
separate virtual disks backed by the same NVMe drive. Cold runs
started after dropping guest caches and remounting. The table shows
geometric means of the per-boot medians of three runs. I used 12
paired rounds for incremental sends and 16 for full sends.

All 81 tests in the btrfs send group passed, including btrfs/277
with experimental stream v3 support. The benchmark streams had the
same sizes and SHA-256 digests as on mainline.

---
Peder Bergan (3):
      btrfs: send: select the clone source during backref walking
      btrfs: send: reuse the last clone source inode and path
      btrfs: send: reuse the clone source leaf for consecutive extents

 fs/btrfs/send.c | 248 +++++++++++++++++++++++++++++++++-----------------------
 1 file changed, 145 insertions(+), 103 deletions(-)
---
base-commit: 1e61db4fe7c354e8414e0ea90424301678ab0d41
change-id: 20261219-perf-btrfs-send-clone-source-dc370a947737

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

