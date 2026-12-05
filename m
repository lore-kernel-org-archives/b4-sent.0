From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v2 0/3] fs/ntfs3: accept later attribute segments written
 by ntfs-3g and ntfs
Date: Sat, 05 Dec 2026 19:27:12 +0100
Message-Id: <20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOSw6CMBBAr0K6drQtH8WV9zAs2jpINbSkUwmGc
 HcprF2++by8mREGi8Su2cwCjpasdyvIQ8ZMp9wTwT5WZpLLSggpQBfgYks54BTRRTAdmjeBkRd
 Z6nOdq0qz9XkI2NppE9+bnemjX2hisqULrQhBB+VMl0ab9NQrihjSurMUffhuYaNImr1B8uJfw
 yiAQ1VUqmw1rzVvb0Pw0btjj6xZluUHU08+2+0AAAA=
X-Change-ID: 20261121-b4-ntfs3-extent-checks-c2825b793a6b
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3512;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=iBBr4AGvpltNeuGG/Gko0hJCVWVYdIVEn07XyujO+ro=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyR8MbZ/zPZzhwJLMw8olFXu5P3kACnibwRw/KJd/+I/
 imeea6po5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABMxfsjIcFV+5vTe39mX7ypM
 kVK4d22mQ/qz8/+OCD3rDlq8v71DR4fhn+Eh3o+tsRxrTOzf1inteLSn5fh2R9emfU1fvLKW79/
 ygR8A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mi_enum_attr() checks every attribute segment on its own, but two of its
checks assume that a later segment (svcn != 0) carries the same flags and
compression unit as the first one, or none at all. Files written by
ntfs-3g and by the ntfs driver do not always match that, and ntfs3 marks
them bad although ntfs-3g, ntfs and ntfsck read and check them fine:

 - a sparse file whose later segments were created before it became
   sparse keeps those segments flagged as normal, and their vcns may lie
   past the end of the volume (patch 1, a regression in v7.3);
 - ntfs-3g stores the compression unit in every segment of a compressed
   file (patch 3).

Patch 2 closes a hole that patch 3 would otherwise open: ntfs3 never
checks that the segment it takes for the first one starts at vcn 0. In
a record without an attribute list, a crafted $DATA segment that starts
at a later vcn is used as the start of the attribute. A nonzero
compression unit kept such a segment off the compressed paths so far.

The two cases above are reproduced on a fragmented 64 MiB volume with
512-byte clusters in QEMU. With the series applied, ntfs3 reads all test
files with the expected contents, the sanitizers stay quiet and the
remaining checks still bound every segment. For patch 2, ntfs-3g writes
a plain and a compressed file, and their $DATA segment is then moved to
start at vcn 16. Without the series ntfs3 loads the plain file, with v1
it loads both, and with v2 it refuses both.

Zhan Xusheng's "fs/ntfs3: accept $Bad covering the last partial
cluster" [1] relaxes the same evcn check for the first segment of
$BadClus:$Bad. The two accept different cases, but they edit the same
comment and lines, so whichever is applied second needs a small manual
merge.

Joas Antonio dos Santos's "ntfs3: reject on-disk c_unit values that
cause shift overflow" [2] adds a bound on c_unit two lines above the
check that patch 2 changes. The two do not conflict in meaning, but the
one applied second needs its context adjusted.

The series is based on the master branch of the ntfs3 tree,
https://github.com/Paragon-Software-Group/linux-ntfs3.git (6ad211033e3e).

[1] https://lore.kernel.org/all/20261119070319.3803611-1-zhanxusheng1024@gmail.com/
[2] https://lore.kernel.org/all/20261108-ntfs3-cunit-fix-v1-1-fb8d02b3f8a2@gmail.com/

---
Changes in v2:
- Patch 1 bounds the end vcn of a later segment by sb->s_maxbytes
  instead of sbi->maxbytes_sparse, which is 16 clusters short of the
  largest file with 32-bit cluster numbers.
- New patch 2: reject a first segment that does not start at vcn 0. v1
  let a crafted compressed segment through in a record without an
  attribute list.
- Patch 3 (patch 2 in v1): commit message says why patch 2 makes the
  relaxed check safe.
- Link to v1: https://patch.msgid.link/20261204-b4-ntfs3-extent-checks-v1-0-646a5fb09b0f@proton.me

---
Ernest Borowski (3):
      fs/ntfs3: do not bound the vcns of later attribute segments by the volume
      fs/ntfs3: reject a first attribute segment that does not start at vcn 0
      fs/ntfs3: do not require compression unit 0 in later attribute segments

 fs/ntfs3/inode.c  | 10 ++++++++++
 fs/ntfs3/record.c | 27 +++++++++++++++++++++++----
 2 files changed, 33 insertions(+), 4 deletions(-)
---
base-commit: 6ad211033e3e31dbbc8c6c1b8a0949adc7ddf2e9
change-id: 20261121-b4-ntfs3-extent-checks-c2825b793a6b

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

