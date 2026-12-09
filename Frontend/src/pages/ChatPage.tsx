import { useEffect, useRef, useState, type FormEvent } from 'react';
import { Send, MessageSquare } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { extractBackendError } from '@/hooks/useFetch';
import type { ChatMessage } from '@/api/types';
import { Card, PageHeader, Button, inputClass, ErrorBanner } from '@/components/ui';

interface ChatApiResponse {
  answer?: string;
  response?: string;
  message?: string;
  result?: string;
  columns?: string[];
  rows?: unknown[][];
  table?: { columns?: string[]; rows?: unknown[][] };
  [key: string]: unknown;
}

export default function ChatPage() {
  const { token, user } = useAuth();
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [input, setInput] = useState('');
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const bottomRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages]);

  const send = async (e?: FormEvent) => {
    e?.preventDefault();
    const prompt = input.trim();
    if (!prompt || sending) return;

    const userMsg: ChatMessage = { id: `u-${Date.now()}`, role: 'user', text: prompt, table: null };
    setMessages((m) => [...m, userMsg]);
    setInput('');
    setSending(true);
    setError(null);

    try {
      const resp = await api.chat(token, prompt);
      const r = (resp ?? {}) as ChatApiResponse;
      const answer = r.answer ?? r.response ?? r.message ?? r.result ?? JSON.stringify(resp);
      const columns = r.table?.columns ?? r.columns;
      const rows = r.table?.rows ?? r.rows;
      setMessages((m) => [
        ...m,
        {
          id: `a-${Date.now()}`,
          role: 'assistant',
          text: answer,
          table: columns && rows ? { columns: columns.map(String), rows: rows.map((row) => (Array.isArray(row) ? row : [row]).map((c) => (c == null ? '' : String(c)))) } : null,
          meta: resp,
        },
      ]);
    } catch (err) {
      setError(extractBackendError(err));
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="flex flex-col h-[calc(100vh-10rem)]">
      <PageHeader
        title="Ask Your System"
        subtitle="Query the database in plain language. Answers come directly from the backend."
      />

      <ErrorBanner message={error ?? ''} onDismiss={() => setError(null)} />

      <Card className="flex-1 flex flex-col overflow-hidden">
        <div className="flex-1 overflow-y-auto px-4 py-5 space-y-4">
          {messages.length === 0 && (
            <div className="h-full flex flex-col items-center justify-center gap-3 text-center py-10">
              <div
                className="flex h-12 w-12 items-center justify-center rounded-full"
                style={{ backgroundColor: 'var(--c-primary-soft)' }}
              >
                <MessageSquare className="h-5 w-5" style={{ color: 'var(--c-text-muted)' }} />
              </div>
              <p className="text-sm font-medium" style={{ color: 'var(--c-text)' }}>Ask a question about the data</p>
              <p className="text-sm max-w-sm" style={{ color: 'var(--c-text-muted)' }}>
                For example: which sellers have the most late deliveries? The backend answers from the database, or
                reports when the answer is not available in our database.
              </p>
            </div>
          )}

          {messages.map((m) => (
            <div key={m.id} className={`flex ${m.role === 'user' ? 'justify-end' : 'justify-start'}`}>
              <div
                className={`max-w-[85%] md:max-w-[70%] rounded-xl px-4 py-2.5 text-sm leading-relaxed ${
                  m.role === 'user' ? 'text-white' : 'border'
                }`}
                style={
                  m.role === 'user'
                    ? { backgroundColor: 'var(--c-primary)' }
                    : { backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }
                }
              >
                <p className="whitespace-pre-wrap break-words">{String(m.text)}</p>
                {m.table && m.table.rows.length > 0 && (
                  <div className="mt-3 overflow-x-auto rounded-lg border" style={{ borderColor: 'var(--c-border)' }}>
                    <table className="w-full text-xs">
                      <thead>
                        <tr style={{ backgroundColor: 'var(--c-primary-soft)' }}>
                          {m.table.columns.map((c, i) => (
                            <th key={i} className="px-2.5 py-1.5 text-left font-semibold whitespace-nowrap" style={{ color: 'var(--c-text)' }}>
                              {c}
                            </th>
                          ))}
                        </tr>
                      </thead>
                      <tbody>
                        {m.table.rows.map((row, ri) => (
                          <tr key={ri} className="border-t" style={{ borderColor: 'var(--c-border)' }}>
                            {row.map((cell, ci) => (
                              <td key={ci} className="px-2.5 py-1.5 font-mono" style={{ color: 'var(--c-text)' }}>
                                {String(cell)}
                              </td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            </div>
          ))}

          {sending && (
            <div className="flex justify-start">
              <div className="rounded-xl border px-4 py-2.5 text-sm" style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text-muted)' }}>
                Querying the backend…
              </div>
            </div>
          )}
          <div ref={bottomRef} />
        </div>

        <form onSubmit={send} className="border-t px-4 py-3 flex items-center gap-2" style={{ borderColor: 'var(--c-border)' }}>
          <input
            type="text"
            value={input}
            onChange={(e) => setInput(e.target.value)}
            placeholder={user ? `${user.full_name.split(' ')[0]}, type your question...` : 'Type your question...'}
            disabled={sending}
            className={inputClass}
            style={{ backgroundColor: 'var(--c-canvas)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          />
          <Button type="submit" loading={sending} disabled={!input.trim()}>
            <Send className="h-4 w-4" />
            <span className="hidden sm:inline">Send</span>
          </Button>
        </form>
      </Card>
    </div>
  );
}
