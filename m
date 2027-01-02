From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:45:29 +0300
Subject: [PATCH v2 3/4] tools/mm/page_owner_sort: avoid reading before the
 record in get_allocator()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-page-owner-sort-fixes-v2-3-98ae62354c64@gmail.com>
References: <20270102-b4-page-owner-sort-fixes-v2-0-98ae62354c64@gmail.com>
In-Reply-To: <20270102-b4-page-owner-sort-fixes-v2-0-98ae62354c64@gmail.com>
To: vbabka@kernel.org, akpm@linux-foundation.org, hannes@cmpxchg.org, 
 david@kernel.org
Cc: caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, audra@redhat.com, 
 topalemirfaruk1@gmail.com, ziy@nvidia.com, surenb@google.com, 
 mhocko@suse.com, brendan.jackman@linux.dev, liam@infradead.org, 
 rppt@kernel.org, aquini@redhat.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890327; l=1875;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=4aXnCKnay76xsbqgA/dwBN4KD/aOdhrP+ZTCLIgxR/4=;
 b=inXOSvDyS7xAcmsh9nFNIU72vc96K5t5pI9y0wwM/5mqVKwcBuNYetl7SGAnEREkA9Ok5Zl44
 KAmnH123eiuAot9e+QiycfvMQcsJKDzN+q69/FBfzXY9Qj/5YgHphTb
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Emir Faruk Topal <linuxgundem@protonmail.com>

get_allocator() decides whether a record came from vmalloc by walking
backwards from "__vmalloc_node_range" to the start of the previous
stack line.  Both backward scans stop only when they see a newline, and
they do not stop at the beginning of the record.

If "__vmalloc_node_range" is on the first or second line of the record,
the scan walks before buf.  AddressSanitizer reports:

  ERROR: AddressSanitizer: heap-buffer-overflow
  READ of size 1
      #0 in get_allocator tools/mm/page_owner_sort.c:501
      #1 in add_list tools/mm/page_owner_sort.c:608

  located 1 bytes before 131072-byte region

Stop both scans at buf.  If there is no earlier newline, treat the
start of the record as the start of the previous line.  Records that
have a preceding line keep the previous labelling.

Fixes: f09654bb8812 ("tools/vm/page_owner_sort.c: provide allocator labelling and update --cull and --sort options")
Signed-off-by: Emir Faruk Topal <linuxgundem@protonmail.com>
---
 tools/mm/page_owner_sort.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/tools/mm/page_owner_sort.c b/tools/mm/page_owner_sort.c
index 81ec8192ca..a277c930ea 100644
--- a/tools/mm/page_owner_sort.c
+++ b/tools/mm/page_owner_sort.c
@@ -498,12 +498,16 @@ static int get_allocator(const char *buf, const char *migrate_info)
 	tmp = strstr(buf, "__vmalloc_node_range");
 	if (tmp) {
 		second_line = tmp;
-		while (*tmp != '\n')
+		while (tmp > buf && *tmp != '\n')
 			tmp--;
-		tmp--;
-		while (*tmp != '\n')
+		if (tmp > buf) {
 			tmp--;
-		first_line = ++tmp;
+			while (tmp > buf && *tmp != '\n')
+				tmp--;
+			if (*tmp == '\n')
+				tmp++;
+		}
+		first_line = tmp;
 		tmp = strstr(tmp, "alloc_pages");
 		if (tmp && first_line <= tmp && tmp < second_line)
 			allocator |= ALLOCATOR_VMALLOC;

-- 
2.47.3

