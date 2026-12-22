From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v3 0/3] fs/ntfs3: accept later attribute segments written
 by ntfs-3g and ntfs
Date: Tue, 22 Dec 2026 13:30:01 +0100
Message-Id: <20261222-b4-ntfs3-extent-checks-v3-0-8e0b50817fc2@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOTW7CMBAF4KsgrxlqTxKXsOIeVRceZ0IMwkEeE
 1Gh3L1x2LBh+ebn03sq4RRY1GHzVImnIGGMS6i2G+UHF08MoVuyQo3WGDRANcTcSwX8yBwz+IH
 9RcDjHhv6bitnSS3Pt8R9eKzwz+8ry53O7HPRygU5YaDkoh/KaEW/rk4yp7IeguQx/a3FJlOYV
 wfU9acOkwENtrau6Um3pPvjLY15jLsrq9Jhwnem+cjgwnS+Qm1b25F178w8z/9Xu3PkNAEAAA=
 =
X-Change-ID: 20261121-b4-ntfs3-extent-checks-c2825b793a6b
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3315;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=bjAQ5di8gaEEH7UZJ9iOBLWodozIWunyx7hQ3S4ePgs=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytXM93F+su6L7YFnslOGtHxSFP7nmaf9ZPVL3AHGbMv
 ywyySW+o5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABN5rMXIcOdq49kppZUv+kz6
 42puirBF37x1OLzuyqftPNcXcbCyVjMy9Mh+0dP7eNz1bMbpLXZp6hY1PtfktLaf/aocMouTU4+
 VDwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mi_enum_attr() checks every attribute segment on its own, but two
of its checks assume that a later segment (svcn != 0) carries the same
flags and compression unit as the first one, or none at all. Files
written by ntfs-3g and by the ntfs driver do not always match that, and
ntfs3 marks them bad although ntfs-3g, ntfs and ntfsck read and check
them fine:

 - a sparse file whose later segments were created before it became
   sparse keeps those segments flagged as normal, and their vcns may lie
   past the end of the volume (patch 1, a regression in v7.3);
 - ntfs-3g stores the compression unit in every segment of a compressed
   file (patch 3).

Patch 2 closes a hole that patch 3 would otherwise open: ntfs3 never
checks that the segment it takes for the first one starts at vcn 0.
In a record without an attribute list, a crafted $DATA segment that
starts at a later vcn is used as the start of the attribute. A nonzero
compression unit kept such a segment off the compressed paths so far.

The two cases above are reproduced on a fragmented 64 MiB volume with
512-byte clusters in QEMU. With the series applied, ntfs3 reads all test
files with the expected contents, and the remaining checks still bound
every segment. For patch 2, ntfs-3g writes a plain and a compressed
file, and their $DATA segment is then moved to start at vcn 16. Without
the series ntfs3 loads the plain file, with v1 it loads both, and with
v2 it refuses both.

Zhan Xusheng's "fs/ntfs3: accept $Bad covering the last partial
cluster" [1] relaxes the same evcn check for the first segment
of $BadClus:$Bad. The two accept different cases, but they edit the same
comment and lines, so whichever is applied second needs a small manual
merge.

Joas Antonio dos Santos's "ntfs3: reject on-disk c_unit values that
cause shift overflow" [2] adds a bound on c_unit two lines above
the check that patch 2 changes. The two do not conflict in meaning, but
the one applied second needs its context adjusted.

The series is based on the master branch of the ntfs3 tree,
https://github.com/Paragon-Software-Group/linux-ntfs3.git (6ad211033e3e).

[1] https://lore.kernel.org/all/20261119070319.3803611-1-zhanxusheng1024@gmail.com/
[2] https://lore.kernel.org/all/20261108-ntfs3-cunit-fix-v1-1-fb8d02b3f8a2@gmail.com/

---
Changes in v3:
- Patch 2: also keep the attribute list while it names a later segment,
  and check the segment in ni_find_attr(). Otherwise, removing the list
  could make a later segment of a crafted file look like the first one.
- Link to v2: https://patch.msgid.link/20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me

---
Ernest Borowski (3):
      fs/ntfs3: do not bound the vcns of later attribute segments by the volume
      fs/ntfs3: reject a first attribute segment that does not start at vcn 0
      fs/ntfs3: do not require compression unit 0 in later attribute segments

 fs/ntfs3/frecord.c | 13 +++++++++----
 fs/ntfs3/inode.c   | 10 ++++++++++
 fs/ntfs3/record.c  | 27 +++++++++++++++++++++++----
 3 files changed, 42 insertions(+), 8 deletions(-)
---
base-commit: 6ad211033e3e31dbbc8c6c1b8a0949adc7ddf2e9
change-id: 20261121-b4-ntfs3-extent-checks-c2825b793a6b

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

