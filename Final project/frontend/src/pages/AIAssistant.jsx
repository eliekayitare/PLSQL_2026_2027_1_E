
import { useState, useRef, useEffect } from 'react'
import { useAuth } from '../context/AuthContext'
import './AIAssistant.css'

const API_URL = 'http://localhost:5000/api'

function AIAssistant() {
  const { token, user } = useAuth()

  const [messages, setMessages] = useState([
    {
      role: 'assistant',
      content: "Hello! I am your DQMS AI Assistant. Ask me about today's appointments, queue status, and DQMS statistics."
    }
  ])

  const [question, setQuestion] = useState('')
  const [loading, setLoading] = useState(false)
  const messagesEndRef = useRef(null)

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({
      behavior: 'smooth'
    })
  }, [messages, loading])

  const sendMessage = async (e) => {
    e.preventDefault()

    const text = question.trim()

    if (!text || loading) return

    if (!token) {
      setMessages(prev => [
        ...prev,
        {
          role: 'assistant',
          content: 'Your session has expired. Please log in again.'
        }
      ])
      return
    }

    setMessages(prev => [
      ...prev,
      { role: 'user', content: text }
    ])

    setQuestion('')
    setLoading(true)

    try {
      const response = await fetch(`${API_URL}/ai-assistant/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({
          message: text
        })
      })

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not process your question.')
      }

      setMessages(prev => [
        ...prev,
        {
          role: 'assistant',
          content: data.answer
        }
      ])
    } catch (error) {
      setMessages(prev => [
        ...prev,
        {
          role: 'assistant',
          content: error.message || 'Something went wrong. Please try again.'
        }
      ])
    } finally {
      setLoading(false)
    }
  }

  return (
    <section className="content-card ai-page">
      <div className="ai-header">
        <div>
          <h2>DQMS AI Assistant</h2>
          <p>Ask questions about your queue and appointment information.</p>
        </div>

        <span className="ai-status">
          <span className="ai-status-dot"></span>
          Local AI Online
        </span>
      </div>

      <div className="ai-user-info">
        Signed in as: <strong>{user?.username || 'DQMS User'}</strong>
      </div>

      <div className="ai-chat-window">
        {messages.map((message, index) => (
          <div
            key={index}
            className={`ai-message ${message.role}`}
          >
            <div className="ai-message-label">
              {message.role === 'assistant' ? 'DQMS Assistant' : 'You'}
            </div>

            <div className="ai-message-content">
              {message.content}
            </div>
          </div>
        ))}

        {loading && (
          <div className="ai-message assistant">
            <div className="ai-message-label">DQMS Assistant</div>
            <div className="ai-message-content">
              Thinking...
            </div>
          </div>
        )}

        <div ref={messagesEndRef} />
      </div>

      <form className="ai-input-form" onSubmit={sendMessage}>
        <input
          type="text"
          value={question}
          onChange={(e) => setQuestion(e.target.value)}
          placeholder="Ask something about DQMS..."
          disabled={loading}
          maxLength={1000}
        />

        <button type="submit" disabled={loading || !question.trim()}>
          {loading ? 'Sending...' : 'Send'}
        </button>
      </form>

      <p className="ai-footer">
        Powered by Ollama and Qwen 2.5. Answers are based on authorized DQMS statistics.
      </p>
    </section>
  )
}

export default AIAssistant
