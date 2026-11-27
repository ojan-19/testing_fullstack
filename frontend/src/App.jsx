import { useState } from 'react'
import heroImg from './assets/hero.png'
import reactLogo from './assets/react.svg'
import viteLogo from './assets/vite.svg'
import './App.css'

const backendlink= import.meta.env.VITE_API_URL
async function requestLeave(days,type){
  const response = await fetch('/api/leave',{
    method: 'POST',
    headers: {'Content-Type':'application/json'},
    body: JSON.stringify({days,type})
  })

  const result = await response.json()
  console.log(result)
}

function App() {
  const [days, setDays] = useState('')
  const [type, setType] = useState('Annual')

  return (
    <>
      <h1>Hello</h1>

      <label htmlFor="days">Number of days off</label>
      <input id="days" type="number" value={days} onChange={(e) => setDays(e.target.value)} />

      <label htmlFor="type">Leave type</label>
      <select id="type" value={type} onChange={(e) => setType(e.target.value)}>
        <option>Annual</option>
        <option>Sick</option>
      </select>

      <button onClick={() => requestLeave(days,type)}>Submit</button>
    </>

  )
}

export default App
