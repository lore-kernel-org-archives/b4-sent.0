From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:36:58 +0300
Subject: [PATCH RESEND 2/4] tools/mm/page_owner_sort: use memmove() to
 strip the timestamp
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-page-owner-sort-fixes-v1-2-ba4f7c687623@gmail.com>
References: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
In-Reply-To: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
To: vbabka@kernel.org, hannes@cmpxchg.org, akpm@linux-foundation.org, 
 david@kernel.org
Cc: surenb@google.com, mhocko@suse.com, brendan.jackman@linux.dev, 
 ziy@nvidia.com, liam@infradead.org, rppt@kernel.org, aquini@redhat.com, 
 audra@redhat.com, caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, 
 Emir Faruk Topal <topalemirfaruk1@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798889817; l=1401;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=uCesDfwdnL/vjqvc9TFJcCuB7OhtA8UmTuNHHhbTK2w=;
 b=gTCqj+Z69k4FiDRBRd4flObmvP0UoFybeVL3gm1wsww+0yV9368NC+N6+8qOIFt8QdrJk23B0
 UNNyD5Liw28BklQYwi3F7IjubmSI7Bpz7PoZi8Qp7TZVQVdGIMb0Jjf
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

remove_pattern() deletes the matched timestamp by copying the rest of
the record over it.  The source and destination overlap, so memcpy() is
undefined for this operation.

The overlap is hidden until the record is NUL-terminated before
remove_pattern() is called.  Once that is fixed, AddressSanitizer
reports it on ordinary input:

  ERROR: AddressSanitizer: memcpy-param-overlap: memory ranges
  [0x...19ab,0x...1a2d) and [0x...19b4, 0x...1a36) overlap
      #0 in memcpy
      #1 in remove_pattern tools/mm/page_owner_sort.c:255
      #2 in add_list tools/mm/page_owner_sort.c:598

Use memmove(), which is defined for overlapping regions.

Fixes: 63a150623a2b ("tools/mm: filter out timestamps for correct collation")
Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
---
 tools/mm/page_owner_sort.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/mm/page_owner_sort.c b/tools/mm/page_owner_sort.c
index ff64315d03..81ec8192ca 100644
--- a/tools/mm/page_owner_sort.c
+++ b/tools/mm/page_owner_sort.c
@@ -252,7 +252,7 @@ static int remove_pattern(regex_t *pattern, char *buf, int len)
 	if (err != 0 || pmatch[1].rm_so == -1)
 		return len;
 
-	memcpy(buf + pmatch[1].rm_so,
+	memmove(buf + pmatch[1].rm_so,
 		buf + pmatch[1].rm_eo, len - pmatch[1].rm_eo);
 
 	return len - (pmatch[1].rm_eo - pmatch[1].rm_so);

-- 
2.47.3

