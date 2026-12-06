import React, { useEffect, useId, useRef, useState } from "react";
import { demoWalletBalance, parseDemoDeposit } from "./demo.js";

export function DemoFunding({ state, dispatch, reserve, note, showDeposit = true }) {
  const dialog = useRef(null);
  const trigger = useRef(null);
  const id = useId();
  const topUp = state.strategy === "topUp";
  const asset = topUp ? "ETH" : "rUSD";
  const available = demoWalletBalance(state);
  const [amount, setAmount] = useState("");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  useEffect(() => {
    if (state.funded[state.strategy] === 0) setNotice("");
  }, [state.funded, state.strategy]);

  const open = () => {
    setAmount("");
    setError("");
    setNotice("");
    dialog.current.showModal();
  };
  const submit = (event) => {
    event.preventDefault();
    const parsed = parseDemoDeposit(amount, available);
    if (parsed === null || state.phase !== "ready") {
      setError(`Enter an amount greater than zero, up to ${available} ${asset}, with at most 6 decimal places.`);
      return;
    }
    dispatch({ type: "deposit", amount });
    setNotice(`Demo deposit added: ${parsed} ${asset}. No wallet transaction was sent.`);
    dialog.current.close();
  };

  return (
    <>
      <div className="reserve-funding">
        <div>
          <span className="reserve-label">{topUp ? "ETH protection reserve" : "rUSD repayment reserve"}</span>
          <strong>{reserve} <small>{asset}</small></strong>
          <p>{note}</p>
        </div>
        {showDeposit && (
          <button ref={trigger} type="button" className="primary-button" disabled={state.phase !== "ready"}
            aria-haspopup="dialog" aria-controls={id} onClick={open}>Deposit funds</button>
        )}
      </div>
      <p className="funding-feedback" role="status">{notice}</p>
      <dialog ref={dialog} id={id} className="deposit-dialog" aria-labelledby={`${id}-title`}
        aria-describedby={`${id}-description`} onClose={() => trigger.current?.focus()}>
        <form onSubmit={submit} noValidate>
          <div className="deposit-heading">
            <h2 id={`${id}-title`}>Deposit {asset} <span className="subtle-badge">Demo</span></h2>
            <button type="button" className="text-button" onClick={() => dialog.current.close()} aria-label="Close deposit dialog">Close</button>
          </div>
          <p id={`${id}-description`}>Simulated funds only. No wallet transaction.</p>
          <label htmlFor={`${id}-amount`}>Amount ({asset})</label>
          <input id={`${id}-amount`} name="amount" type="text" inputMode="decimal" autoComplete="off"
            autoFocus required value={amount} placeholder={topUp ? "0.0005" : "0.5"}
            aria-invalid={!!error} aria-describedby={`${id}-available${error ? ` ${id}-error` : ""}`}
            onChange={(event) => { setAmount(event.target.value); setError(""); }} />
          <p id={`${id}-available`}>Simulated wallet available: {available} {asset}</p>
          {error && <p id={`${id}-error`} className="wallet-error" role="alert">{error}</p>}
          <div className="deposit-actions">
            <button type="button" className="secondary-button" onClick={() => dialog.current.close()}>Cancel</button>
            <button type="submit" className="primary-button" disabled={available <= 0 || state.phase !== "ready"}>Add demo funds</button>
          </div>
        </form>
      </dialog>
    </>
  );
}
