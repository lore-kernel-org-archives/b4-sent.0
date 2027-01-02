From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:36:59 +0300
Subject: [PATCH RESEND 3/4] tools/mm/page_owner_sort: avoid reading before
 the record in get_allocator()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-page-owner-sort-fixes-v1-3-ba4f7c687623@gmail.com>
References: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
In-Reply-To: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
To: vbabka@kernel.org, hannes@cmpxchg.org, akpm@linux-foundation.org, 
 david@kernel.org
Cc: surenb@google.com, mhocko@suse.com, brendan.jackman@linux.dev, 
 ziy@nvidia.com, liam@infradead.org, rppt@kernel.org, aquini@redhat.com, 
 audra@redhat.com, caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, 
 Emir Faruk Topal <topalemirfaruk1@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798889817; l=1874;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=nTfBLElBBxHSUr6c6hXMS52Ddhk5qNOrkV1PayvT2io=;
 b=KsiPkrnVkmbOQcd16lMirGM9YgMgqYsh7n1v5PVuC1/2DiAE34ReizYk1U/IofyIid+optxX8
 veYvd/tunNdC4HodTJ/4THLXBcsAD7FnuBqJBFw80+Vs2QMfTusVfpP
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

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
Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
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

