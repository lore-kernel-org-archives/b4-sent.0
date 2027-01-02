From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:37:00 +0300
Subject: [PATCH RESEND 4/4] tools/mm/page_owner_sort: reset the PFN line
 before reading each record
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-page-owner-sort-fixes-v1-4-ba4f7c687623@gmail.com>
References: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
In-Reply-To: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
To: vbabka@kernel.org, hannes@cmpxchg.org, akpm@linux-foundation.org, 
 david@kernel.org
Cc: surenb@google.com, mhocko@suse.com, brendan.jackman@linux.dev, 
 ziy@nvidia.com, liam@infradead.org, rppt@kernel.org, aquini@redhat.com, 
 audra@redhat.com, caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, 
 Emir Faruk Topal <topalemirfaruk1@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798889817; l=1464;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=Y8a1unnSKxd/p8QY9EIydh5jNAeuHtS3jA+B5D+oQ/s=;
 b=NzUrOzW7UlP3jDTh8smLsnX6iiUygjLq2R6eoALRcCP0nZnt230mwyMm1JOip9CK6+0NhAD4S
 K4AX+XYKwxXCNXxWpUdsAb4SBVIPND26sO6izmKanEjankUeR7vi1SL
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

read_block() copies a "PFN" line into ext_buf, and get_allocator() uses
that string to see whether the allocation came from CMA.  ext_buf is
allocated with malloc() and is not cleared when a record has no "PFN"
line.

The first such record therefore passes uninitialized heap memory to
get_allocator().  A later record without a "PFN" line reuses the "PFN"
line of an earlier record, so it can be labelled with the wrong
allocator.  For example, a record that follows a CMA record and has no
"PFN" line of its own is printed as "allocated by CMA" instead of
"allocated by OTHERS".

Clear ext_buf at the start of read_block(), so a record without a "PFN"
line is classified from an empty string.

Fixes: f09654bb8812 ("tools/vm/page_owner_sort.c: provide allocator labelling and update --cull and --sort options")
Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
---
 tools/mm/page_owner_sort.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/tools/mm/page_owner_sort.c b/tools/mm/page_owner_sort.c
index a277c930ea..13aea2ccd5 100644
--- a/tools/mm/page_owner_sort.c
+++ b/tools/mm/page_owner_sort.c
@@ -123,6 +123,8 @@ int read_block(char *buf, char *ext_buf, int buf_size, FILE *fin)
 {
 	char *curr = buf, *const buf_end = buf + buf_size;
 
+	ext_buf[0] = '\0';
+
 	while (buf_end - curr > 1 && fgets(curr, buf_end - curr, fin)) {
 		if (*curr == '\n') { /* empty line */
 			return curr - buf;

-- 
2.47.3

