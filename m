From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH 0/2] fs/ntfs3: accept later attribute segments written by
 ntfs-3g and ntfs
Date: Fri, 04 Dec 2026 22:31:25 +0100
Message-Id: <20261204-b4-ntfs3-extent-checks-v1-0-646a5fb09b0f@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSw7CMAwFr1J5jQVJoXyugljExiUBEVAcqkpV7
 96kLOfpzUygkoIoXJoJkgxBwycWMJsG2Lv4EAz3wmB3tjPGGqQ9xtxrizJmiRnZC78U2Z7sgY7
 n1nUERf4m6cO4hq+3P+uPnsK51uqDnApScpF9ndbo9u00S4J5XgDxnlDNmQAAAA==
X-Change-ID: 20261121-b4-ntfs3-extent-checks-c2825b793a6b
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2253;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=CpGQ8GMcacg0eAnJ040Owj4y2zJNlAPIdYr8nHf7diw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxhQ92mxH8c3+fZm9x/IP/09IQy+V5jsW2H38jOz70qN
 e38+48nOkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjAR6zMM/5Sdbxb/KY28evBy
 vJXjo79z664sOCO5Zvd85a3e2/KCc10YGaZZ1U4Xu24l3JWW8GyBjnpTldoHk5NlVlv6Nn4/+fr
 +DwYA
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
   file (patch 2).

Both are reproduced on a fragmented 64 MiB volume with 512-byte clusters
in QEMU. With the series applied, ntfs3 reads all test files with the
expected contents, the sanitizers stay quiet and the remaining checks
still bound every segment.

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
Ernest Borowski (2):
      fs/ntfs3: do not bound the vcns of later attribute segments by the volume
      fs/ntfs3: do not require compression unit 0 in later attribute segments

 fs/ntfs3/record.c | 27 +++++++++++++++++++++++----
 1 file changed, 23 insertions(+), 4 deletions(-)
---
base-commit: 6ad211033e3e31dbbc8c6c1b8a0949adc7ddf2e9
change-id: 20261121-b4-ntfs3-extent-checks-c2825b793a6b

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

