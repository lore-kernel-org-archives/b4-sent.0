From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 19 Dec 2026 10:31:14 +0800
Subject: [PATCH 2/2] tracing/user_events: Fix underflow and bounds checks
 in user_event_validate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-fix-user-events-p0-v1-2-a79b9532b6e4@gmail.com>
References: <20261219-fix-user-events-p0-v1-0-a79b9532b6e4@gmail.com>
In-Reply-To: <20261219-fix-user-events-p0-v1-0-a79b9532b6e4@gmail.com>
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Beau Belgrave <beaub@linux.microsoft.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797647480; l=2833;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=Gl4Jd9nLA+kAOCWjY/NUnAh++OINAKj+QPvYupACu+o=;
 b=QNGRIfuIjuHeIIXy4iRHWh6LzF3fDM40G4vmMe4Z4dB6WaFMdkhpCB1O1KIo91nTvvlQSCBMw
 Q/0mG0WBy34BqrXPLOdjIJJ2TT3BeegT78tYGf8ikiZ0W7a6k8etFZ8
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

user_event_validate() checks that dynamic fields do not extend past the
end of the event buffer, but it does not validate that size is non-zero
before dereferencing *(char *)(pos - 1) under VALIDATOR_ENSURE_NULL, nor
that non-relative __data_loc offsets start at or after struct
trace_entry.

This causes three defects:

1. For a __data_loc char[] field with loc set to 0 (offset 0, size 0),
   pos equals data and *(char *)(pos - 1) reads one byte before the
   event buffer. In user_event_perf(), data points to offset 0 of the
   per-CPU perf_trace_buf allocation, causing a 1-byte out-of-bounds
   read; in user_event_ftrace(), it reads the preceding
   ring_buffer_event header.

2. For any VALIDATOR_ENSURE_NULL field with size 0, *(char *)(pos - 1)
   inspects the byte immediately preceding the field rather than the
   string data (for __rel_loc with loc 0, the MSB of loc is always 0;
   for __data_loc at offset sizeof(struct trace_entry), it reads the MSB
   of trace_entry.pid), allowing non-NUL-terminated dynamic strings to
   pass validation.

3. For non-empty __data_loc fields with offset < sizeof(struct
   trace_entry), the field overlaps the trace_entry header, which in
   user_event_perf() is not yet initialized before
   perf_trace_buf_submit().

Reject non-empty non-relative __data_loc fields whose offset falls
before sizeof(struct trace_entry), while still allowing empty binary
__data_loc arrays with loc 0. Require size to be non-zero before
dereferencing *(char *)(pos - 1) under VALIDATOR_ENSURE_NULL.

Fixes: 2467cda1b5c9 ("user_events: Validate user payloads for size and null termination")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 kernel/trace/trace_events_user.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/kernel/trace/trace_events_user.c b/kernel/trace/trace_events_user.c
index bb03661bb170..8c251999efdb 100644
--- a/kernel/trace/trace_events_user.c
+++ b/kernel/trace/trace_events_user.c
@@ -1612,10 +1612,13 @@ static int user_event_validate(struct user_event *user, void *data, int len)
 		offset = loc & 0xffff;
 		size = loc >> 16;
 
-		if (likely(validator->flags & VALIDATOR_REL))
+		if (likely(validator->flags & VALIDATOR_REL)) {
 			pos += offset + sizeof(loc);
-		else
+		} else {
+			if (unlikely(size && offset < sizeof(struct trace_entry)))
+				return -EFAULT;
 			pos = data + offset;
+		}
 
 		pos += size;
 
@@ -1623,7 +1626,7 @@ static int user_event_validate(struct user_event *user, void *data, int len)
 			return -EFAULT;
 
 		if (likely(validator->flags & VALIDATOR_ENSURE_NULL))
-			if (unlikely(*(char *)(pos - 1) != '\0'))
+			if (unlikely(!size || *(char *)(pos - 1) != '\0'))
 				return -EFAULT;
 	}
 

-- 
Git-157)

