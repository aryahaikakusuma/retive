import React from "react";
import { Link } from "react-router-dom";
import { Brand, Icon, Silk } from "./ui.jsx";
import { V2_DEPLOYMENT } from "./live.js";
import { V2_PROOF } from "./proof.js";
import { useAmbient, useReveal } from "./motion.jsx";

export function Home({ startDemo }) {
  const revealRef = useReveal();
  const liquidRef = useAmbient();
  return (
    <main id="main-content" className="home-page" tabIndex={-1} ref={revealRef}>
      <section className="home-hero">
        <div className="home-intro">
          <span className="eyebrow" data-reveal="">AUTONOMOUS POSITION PROTECTION</span>
          <h1 data-reveal="" data-delay="70">
            Markets move.
            <br />
            You don’t have to.
          </h1>
          <p data-reveal="" data-delay="140">
            Retive watches for risk and adds collateral or repays debt from a
            reserve you fund. On-chain reactions, designed to give your position
            breathing room.
          </p>
          <div className="home-actions" data-reveal="" data-delay="210">
            <Link className="primary-button" to="/dashboard">
              Open dashboard <Icon name="arrow" size={17} />
            </Link>
            <Link className="text-button" to="/docs">
              Learn more <Icon name="arrow" size={16} />
            </Link>
          </div>
        </div>
        <div className="home-preview" data-reveal="" data-delay="140">
          <Silk />
          <div className="preview-top">
            <span>
              <Brand name="ethereum" /> ETH / rUSD
            </span>
            <span className="subtle-badge">Illustrative position</span>
          </div>
          <div className="preview-health">
            <span>A little more breathing room.</span>
            <strong>
              2.00<span>HF</span>
            </strong>
            <span className="health-badge">
              <Icon name="shield" size={14} />
              After a simulated repayment
            </span>
          </div>
          <div className="preview-journey">
            <span>
              <small>PRICE DROPS</small>1.30 <span>HF</span>
            </span>
            <Icon name="arrow" size={22} />
            <span>
              <small>RESERVE REPAYS</small>0.35 <span>rUSD</span>
            </span>
          </div>
          <p>Illustration only. Explore the full sequence in Demo mode.</p>
        </div>
      </section>
      <div className="network-rail">
        <span>A reactive loop across two networks</span>
        <div>
          <Brand name="base" />
          <strong>Base</strong>
          <span className="rail-separator" />
          <Brand name="reactive" />
        </div>
      </div>
      <section className="home-mechanism" aria-labelledby="mechanism-title">
        <div className="section-intro" data-reveal="">
          <span className="eyebrow">FROM VOLATILITY TO ACTION</span>
          <h2 id="mechanism-title">
            A safety net.
            <br />
            Not another screen to watch.
          </h2>
          <p>
            A health-factor event starts the loop. Retive evaluates the risk,
            then asks a callback to repay part of the debt. No off-chain keeper
            bot.
          </p>
          <Link className="text-button" to="/docs#reactive-loop">
            Learn more about the mechanism <Icon name="arrow" size={16} />
          </Link>
        </div>
        <ol className="mechanism-steps">
          <li data-reveal="">
            <span className="mechanism-number">01</span>
            <div>
              <span className="step-chain">
                <Brand name="base" decorative />
                BASE SEPOLIA
              </span>
              <h3>Detect the change.</h3>
              <p>
                The lending contract emits an updated health factor when the
                position changes.
              </p>
            </div>
          </li>
          <li data-reveal="" data-delay="80">
            <span className="mechanism-number">02</span>
            <div>
              <span className="step-chain">
                <Brand name="reactive" />
                <span>LASNA</span>
              </span>
              <h3>React to the risk.</h3>
              <p>
                The V2 Reactive contract forwards health events. The Base
                callback starts recovery at or below 1.30.
              </p>
            </div>
          </li>
          <li data-reveal="" data-delay="160">
            <span className="mechanism-number">03</span>
            <div>
              <span className="step-chain">
                <Brand name="base" decorative />
                BASE SEPOLIA
              </span>
              <h3>Repay. Make room.</h3>
              <p>
                The callback uses the pre-funded rUSD reserve to reduce debt and
                improve the health factor.
              </p>
            </div>
          </li>
        </ol>
      </section>
      <section className="reserve-section" data-reveal="">
        <div>
          <span className="eyebrow">A RESERVE WITH A PURPOSE</span>
          <h2>
            Your collateral stays put.
            <br />
            Your reserve does the work.
          </h2>
        </div>
        <div>
          <p>
            V2 ETH top-up restored health from 1.30 to 2.00 in a verified testnet
            run. V1 repayment has separate historical proof. Each action uses its own reserve;
            callback ETH and lREACT pay network execution separately.
          </p>
          <p>
            Protection depends on a funded reserve, correct wiring, and
            successful delivery. Retive is experimental, not a guarantee against
            liquidation.
          </p>
          <Link className="text-button" to="/docs#reserves">
            Understand the reserve <Icon name="arrow" size={15} />
          </Link>
        </div>
      </section>
      <section className="home-closing">
        <div className="closing-liquid ambient-motion" aria-hidden="true" ref={liquidRef} data-moving="false">
          <span className="liquid-shape liquid-shape-one" />
          <span className="liquid-shape liquid-shape-two" />
        </div>
        <span className="eyebrow" data-reveal="">TRY IT WITHOUT THE RISK</span>
        <h2 data-reveal="" data-delay="70">Less watching. More living.</h2>
        <p>
          Start at 1.60, trigger protection at 1.30, and aim for 2.00 with
          capped steps. Try the simulated recovery cycle.
        </p>
        <Link className="primary-button" to="/dashboard" onClick={startDemo}>
          Explore the demo <Icon name="arrow" size={17} />
        </Link>
        <small>No wallet. No real funds. No transactions.</small>
      </section>
    </main>
  );
}

const docSections = [
  ["overview", "Overview"],
  ["reactive-loop", "The reactive loop"],
  ["health-factor", "Health factor"],
  ["reserves", "Reserves & gas"],
  ["demo-live", "Demo & Live modes"],
  ["deployment", "Deployment"],
  ["limitations", "Limitations"],
];

export function Docs() {
  const ADDRESSES = V2_DEPLOYMENT.addresses;
  const contracts = [
    [
      "MockLendingV2",
      "Base Sepolia",
      ADDRESSES.lending,
      "https://sepolia.basescan.org",
    ],
    [
      "MockUSD · rUSD",
      "Base Sepolia",
      ADDRESSES.token,
      "https://sepolia.basescan.org",
    ],
    [
      "RetiveReactiveV2",
      "Reactive Lasna",
      ADDRESSES.reactive,
      "https://lasna.reactscan.net",
    ],
    [
      "RetiveCallbackV2",
      "Base Sepolia",
      ADDRESSES.callback,
      "https://sepolia.basescan.org",
    ],
    [
      "CollateralReserve",
      "Base Sepolia",
      ADDRESSES.collateralVault,
      "https://sepolia.basescan.org",
    ],
  ];
  return (
    <main id="main-content" className="docs-page" tabIndex={-1}>
      <div className="docs-header">
        <span className="eyebrow">THE RETIVE FIELD GUIDE</span>
        <h1>Understand your safety net.</h1>
        <p>
          The mechanism, the numbers, and what this testnet build can—and
          cannot—do.
        </p>
      </div>
      <div className="docs-layout">
        <aside>
          <nav aria-label="Documentation sections">
            <span>ON THIS PAGE</span>
            {docSections.map(([id, title]) => (
              <a key={id} href={`#${id}`}>
                {title}
              </a>
            ))}
          </nav>
          <Link className="text-button" to="/dashboard">
            Open dashboard <Icon name="arrow" size={14} />
          </Link>
        </aside>
        <article>
          <section id="overview">
            <span className="doc-index">01 / OVERVIEW</span>
            <h2>Protection that reacts.</h2>
            <p>
              Retive is an experimental lending-position guard. It links a mock
              lending protocol on Base Sepolia to a Reactive contract on Lasna.
              When the configured user’s health factor reaches 1.30 or below,
              V2 can begin capped recovery toward 2.00: add ETH collateral or
              repay rUSD debt from the selected reserve, with no asset fallback.
            </p>
            <p>
              The goal is simple: create more room between a lending position
              and its liquidation threshold without requiring a person to submit
              every repayment manually.
            </p>
            <div className="doc-callout">
              <Icon name="info" size={19} />
              <p>
                This deployment is a single-user testnet experiment. Connecting
                a wallet reads its position; it does not create a position, fund
                a reserve, or enroll that wallet in protection.
              </p>
            </div>
          </section>
          <section id="reactive-loop">
            <span className="doc-index">02 / MECHANISM</span>
            <h2>The reactive loop.</h2>
            <div className="docs-network-flow">
              <span>
                <Brand name="base" />
                Base Sepolia
              </span>
              <Icon name="arrow" />
              <span>
                <Brand name="reactive" />
                Lasna
              </span>
              <Icon name="arrow" />
              <span>
                <Brand name="base" />
                Base Sepolia
              </span>
            </div>
            <ol className="doc-list">
              <li>
                <h3>An origin event reports the position.</h3>
                <p>
                  The lending protocol emits <code>HealthFactorUpdated</code>{" "}
                  for the user. In this demo, the contract owner controls the
                  ETH price; there is no external price oracle.
                </p>
              </li>
              <li>
                <h3>Lasna forwards health events.</h3>
                <p>
                  V2 subscribes to the relevant Base event and user, forwarding
                  valid health events to the callback. This includes continuation
                  and target-reaching events; even skipped callbacks can incur fees.
                  Verified V1 instead requests only for health strictly below 1.30.
                </p>
              </li>
              <li>
                <h3>The callback manages recovery.</h3>
                <p>
                  V2 authenticates the sender, rejects duplicate and stale events,
                  and checks current health. At or below 1.30 it starts a recovery
                  cycle, continuing above the trigger toward 2.00. Each callback
                  spends at most 0.25 rUSD or 0.00025 ETH, the selected reserve,
                  and the amount still needed. There is no asset fallback.
                  Recovery stops when a callback observes the target, the reserve
                  runs out, or the user changes the action.
                </p>
              </li>
            </ol>
            <p>
              An origin event alone does not prove completion. The full sequence
              needs matching origin, Reactive, and callback receipts for every
              step. Callbacks observe health at delivery, not continuously: a
              temporary external recovery above 2.00 followed by a decline before
              delivery does not necessarily end the cycle. Refilling an exhausted
              reserve does not restart it above 1.30.
            </p>
          </section>
          <section id="health-factor">
            <span className="doc-index">03 / POSITION HEALTH</span>
            <h2>One number. More context.</h2>
            <p>
              Health factor compares liquidation-adjusted collateral value with
              outstanding debt. The mock protocol uses an 80% liquidation
              threshold.
            </p>
            <div className="formula">
              Health factor = (ETH collateral × ETH price × 0.80) ÷ rUSD debt
            </div>
            <div className="doc-table-wrap">
              <table>
                <caption>
                  Illustrative demo position · 0.001 ETH collateral
                </caption>
                <thead>
                  <tr>
                    <th>State</th>
                    <th>ETH price</th>
                    <th>Debt</th>
                    <th>Health factor</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <th>Initial</th>
                    <td>$2,000</td>
                    <td>1.00 rUSD</td>
                    <td>1.60</td>
                  </tr>
                  <tr>
                    <th>Recovery triggers</th>
                    <td>$1,625</td>
                    <td>1.00 rUSD</td>
                    <td>1.30</td>
                  </tr>
                  <tr>
                    <th>After two repayments</th>
                    <td>$1,625</td>
                    <td>0.65 rUSD</td>
                    <td>2.00</td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p>
              A value below 1.00 indicates insufficient liquidation-adjusted
              collateral. The 1.30 trigger adds a buffer, not a guarantee.
              Debt-free positions have no finite health factor; Live mode labels
              them “No debt.” The dashboard scale is illustrative, not a
              calibrated forecast.
            </p>
          </section>
          <section id="reserves">
            <span className="doc-index">04 / FUNDING</span>
            <h2>Protection reserves are not gas funds.</h2>
            <dl className="funding-list">
              <div>
                <dt>rUSD reserve</dt>
                <dd>
                  Mock tokens held by the Base callback for debt repayment. The
                  sample starts with 0.50 rUSD. At the 1.30 trigger, two V2
                  callbacks repay 0.25 then 0.10 rUSD, leaving 0.15 rUSD and reaching 2.00.
                </dd>
              </div>
              <div>
                <dt>ETH protection reserve · V2</dt>
                <dd>
                  User-funded ETH in a separate vault, not in the callback gas balance.
                  Auto top-up adds up to 0.00025 ETH as collateral per action and does not reduce debt.
                  The sample reserve starts at 0.0005 ETH and reaches only 1.95.
                  At $1,625, reaching 2.00 needs 0.000538461538461539 ETH across
                  three spending callbacks. Deposit at least 0.000039 ETH more before
                  the Demo starts. The final step spends only what is still needed.
                  The verified V2 run used 0.0006 ETH and reached the target;
                  this Demo deliberately starts with less to show exhaustion.
                </dd>
              </div>
              <div>
                <dt>Execution ETH on Base Sepolia</dt>
                <dd>
                  Native funds for callback execution costs. These are separate
                  from the user’s ETH collateral in the lending protocol.
                </dd>
              </div>
              <div>
                <dt>lREACT on Lasna</dt>
                <dd>
                  Native funds on the Reactive contract for automation costs.
                  This is not a repayment reserve or the connected wallet’s
                  balance.
                </dd>
              </div>
            </dl>
            <p>
              A funded reserve alone does not mean the complete system is
              healthy. Network availability, gas funding, subscriptions, and
              callback wiring all matter.
            </p>
          </section>
          <section id="demo-live">
            <span className="doc-index">05 / USING THE DASHBOARD</span>
            <h2>Demo is simulated. Live is not.</h2>
            <h3>Explore Demo mode</h3>
            <p>
              The dashboard reads Account, then Policy, then Reserve, then Status.
              In Policy, choose Off, Auto repay (reduces debt with rUSD), or Auto top-up
              (adds ETH collateral and leaves debt unchanged). Deposit funds, on the
              reserve, opens a simulated funding dialog. It does not deposit collateral
              or repay immediately. The sample wallet supplies up to 5 rUSD or 0.005 ETH.
              No wallet transaction is sent. Simulate price drop sits on the account,
              and only while a policy is armed. Reset restores the sample funds.
              Off stops spending, not callback fees. The position is the test market,
              ETH / rUSD, not a live lending product.
            </p>
            <p>
              Detection at 850 ms and each 1,050 ms spending step are scripted,
              not observed network performance. Repayment completes at 3,850 ms;
              a funded three-step top-up completes at 4,900 ms. Navigating between pages
              preserves the demo; switching modes resets it. Reloading starts
              over.
            </p>
            <h3>Connect for Live mode</h3>
            <p>
              Choose Live, then Test market or Aave. Aave is the default. Connect an
              installed browser wallet and switch to Base Sepolia (chain ID 84532).
              Test market reads the isolated Retive mock: collateral, debt, price,
              and health factor. Aave reads getUserAccountData on the Aave V3 Pool
              at 0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27. Collateral and debt are
              8-decimal USD. A zero-debt account returns the maximum health factor
              and is shown as “No debt”; Retive cannot protect it. Aave is read-only
              and has no Retive policy or reserve. Live polls every 15 seconds while
              the dashboard is open and the network is correct.
            </p>
            <p>
              The callback configuration is read separately. Its reserve and
              threshold are shown as yours only when its{" "}
              <code>protectedUser</code> matches your connected address. Another
              wallet will see an explicit unconfigured state. Failed reads are
              unavailable, never replaced with demo values.
            </p>
            <p>
              Wallet connection requests access to your public address. This
              interface does not request signatures, deposits, approvals,
              reserve funding, or repayment transactions. The automatic-protection switch
              affects the local demo only; live configuration is read-only.
              Mobile WalletConnect QR pairing is not included.
            </p>
          </section>
          <section id="deployment">
            <span className="doc-index">06 / TESTNET DEPLOYMENT</span>
            <h2>V2 top-up recovery, verified on-chain.</h2>
            <p>
              A Base price drop triggered four Lasna reactions and four Base callbacks:
              three capped ETH top-ups, then a Healthy skip. Health moved from
              1.30 to 1.625 to 1.95 to at least 2.00. The vault spent
              0.000538461538461539 ETH; debt stayed at 1 rUSD and the 0.5 rUSD
              repayment reserve was untouched. These are historical results for
              the configured test wallet, not a live status for your wallet.
            </p>
            <p>
              Live now reads the isolated V2 contracts below. V1 repayment remains
              separate historical evidence; V2 Repay has not been live-proven.
            </p>
            <div className="contract-list">
              {contracts.map(([name, chain, address, explorer]) => (
                <a
                  key={name}
                  href={`${explorer}/address/${address}`}
                  target="_blank"
                  rel="noreferrer"
                >
                  <span>
                    <strong>{name}</strong>
                    <small>{chain}</small>
                  </span>
                  <code>{address}</code>
                  <Icon name="external" size={15} />
                </a>
              ))}
            </div>
            <h3>Follow the historical receipt chain</h3>
            <p>
              <a href={`https://sepolia.basescan.org/tx/${V2_PROOF.trigger}`} target="_blank" rel="noreferrer">
                Base price-drop trigger · block 66786587
              </a>
            </p>
            <ol>
              {V2_PROOF.steps.map((step) => (
                <li key={step.callback}>
                  <strong>{step.label}</strong>
                  <div className="inline-links">
                    <a href={`https://lasna.reactscan.net/tx/${step.reaction}`} target="_blank" rel="noreferrer">{step.label} · Lasna reaction</a>
                    <a href={`https://sepolia.basescan.org/tx/${step.callback}`} target="_blank" rel="noreferrer">{step.label} · Base callback</a>
                  </div>
                </li>
              ))}
            </ol>
            <h3>Why is live latency blank?</h3>
            <p>
              This V2 run took 3.8 seconds from trigger to final spend using Base
              millisecond block timestamps. That is one observed testnet run, not
              a latency guarantee or a measurement for your current position. Live
              event history is not indexed here, so the current-position latency stays
              blank. Browser timers and scripted Demo timing are not network measurements.
            </p>
          </section>
          <section id="limitations">
            <span className="doc-index">07 / KNOW THE LIMITS</span>
            <h2>A prototype, not a promise.</h2>
            <ul className="limitations-list">
              <li>Testnet only, unaudited, and not intended for real funds.</li>
              <li>
                The lending protocol uses mock debt and an owner-controlled
                price. It has no interest accrual, production oracle, or
                liquidation engine.
              </li>
              <li>
                V2 TopUp has one verified recovery run, not a production safety
                guarantee. V2 Repay is locally tested, not live-proven. Live deposits
                and action changes remain disabled in this read-only interface.
              </li>
              <li>
                The deployed guard and callback are configured for one protected
                user. General wallet onboarding is not implemented.
              </li>
              <li>
                Live event history, subscription-health checks, and verified
                loop latency are not implemented in this UI.
              </li>
              <li>
                Insufficient funds, rapid market moves, RPC failures, or delayed
                callback delivery can prevent successful protection.
              </li>
            </ul>
            <Link className="primary-button" to="/dashboard">
              Explore the dashboard <Icon name="arrow" size={16} />
            </Link>
          </section>
        </article>
      </div>
    </main>
  );
}

export function NotFound() {
  return (
    <main id="main-content" className="not-found" tabIndex={-1}>
      <span className="eyebrow">404 / PAGE NOT FOUND</span>
      <h1>This route doesn’t lead to a position.</h1>
      <p>Head back to Retive or open the dashboard.</p>
      <Link className="primary-button" to="/">
        Back to Home <Icon name="arrow" size={16} />
      </Link>
    </main>
  );
}
