// Pass provider rates in USD per million tokens. No model calls.
const [users, daily, input, output, inRate, outRate, extras, hosting] = process.argv.slice(2).map(Number)
if (![users,daily,input,output,inRate,outRate,extras,hosting].every(n=>Number.isFinite(n)&&n>=0)) throw Error('Provide users dailyCalls inputTokens outputTokens inputRate outputRate toolsUSDPerCall hostingUSD')
const calls=30*users*daily
const usd=hosting+calls*((input*inRate+output*outRate)/1e6+extras)
console.log({calls, estimatedMonthlyUSD:usd.toFixed(2)})
