import { useState } from 'react';
import { BadgeCheck, CheckCircle2, CreditCard, Info, Minus, Plus, Users } from 'lucide-react';

const ADMIN_MONTHLY_COP = 35000;
const ADDITIONAL_DRIVER_ONETIME_COP = 15000;

const formatCop = (amount) =>
  `$${new Intl.NumberFormat('es-CO', { maximumFractionDigits: 0 }).format(amount)} COP`;

export default function Suscripciones() {
  const [driverCountInput, setDriverCountInput] = useState('0');
  const [paymentSimulated, setPaymentSimulated] = useState(false);
  const additionalDrivers = Math.max(0, Number.parseInt(driverCountInput, 10) || 0);
  const additionalDriversTotal = additionalDrivers * ADDITIONAL_DRIVER_ONETIME_COP;
  const initialTotal = ADMIN_MONTHLY_COP + additionalDriversTotal;

  const updateDriverCount = (value) => {
    if (!/^\d*$/.test(value)) return;
    setDriverCountInput(value);
    setPaymentSimulated(false);
  };

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-warning/40 bg-warning/10 p-4 text-sm text-warning">
        <div className="flex items-start gap-3">
          <Info size={18} className="mt-0.5 shrink-0" />
          <p>
            <strong>Demostración:</strong> los pagos son simulados. No se procesa ningún cobro,
            no se solicitan datos bancarios y no se modifica la base de datos.
          </p>
        </div>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.2fr_0.8fr]">
        <div className="space-y-6">
          <section className="card p-6">
            <div className="flex items-start gap-4">
              <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl bg-danger/15 text-danger-bright">
                <BadgeCheck size={24} />
              </span>
              <div className="flex-1">
                <p className="section-title mb-1">Plan base</p>
                <h2 className="text-xl font-black text-text">Administrativo</h2>
                <p className="mt-2 text-sm text-muted">
                  Acceso al panel administrativo de SmartRoad S.O.S.
                </p>
              </div>
              <div className="text-right">
                <p className="text-2xl font-black text-text">{formatCop(ADMIN_MONTHLY_COP)}</p>
                <p className="text-xs text-muted">por mes</p>
              </div>
            </div>
            <div className="mt-5 flex flex-wrap gap-2">
              <span className="rounded-full border border-border bg-surface-2 px-3 py-1 text-[11px] font-semibold text-muted">
                Panel de administración
              </span>
              <span className="rounded-full border border-border bg-surface-2 px-3 py-1 text-[11px] font-semibold text-muted">
                Gestión de la flota
              </span>
            </div>
          </section>

          <section className="card p-6">
            <div className="flex items-start gap-4">
              <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl bg-info/15 text-info">
                <Users size={24} />
              </span>
              <div className="flex-1">
                <p className="section-title mb-1">Conductores adicionales</p>
                <h2 className="text-xl font-black text-text">Pago único por conductor</h2>
                <p className="mt-2 text-sm text-muted">
                  Se suma una sola vez al pago inicial; no cambia el valor mensual recurrente.
                </p>
              </div>
              <div className="text-right">
                <p className="text-2xl font-black text-text">
                  {formatCop(ADDITIONAL_DRIVER_ONETIME_COP)}
                </p>
                <p className="text-xs text-muted">por conductor · una sola vez</p>
              </div>
            </div>

            <div className="mt-6 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <label htmlFor="additional-driver-count" className="text-sm font-bold text-text">
                ¿Cuántos conductores desea agregar?
              </label>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  aria-label="Restar un conductor"
                  disabled={additionalDrivers === 0}
                  onClick={() => updateDriverCount(String(additionalDrivers - 1))}
                  className="flex h-10 w-10 items-center justify-center rounded-lg border border-border text-muted transition hover:bg-surface-2 disabled:cursor-not-allowed disabled:opacity-40"
                >
                  <Minus size={16} />
                </button>
                <input
                  id="additional-driver-count"
                  aria-label="Cantidad de conductores adicionales"
                  type="number"
                  min="0"
                  step="1"
                  value={driverCountInput}
                  onChange={(event) => updateDriverCount(event.target.value)}
                  className="field w-24 text-center font-mono text-lg font-bold tabular"
                />
                <button
                  type="button"
                  aria-label="Agregar un conductor"
                  onClick={() => updateDriverCount(String(additionalDrivers + 1))}
                  className="flex h-10 w-10 items-center justify-center rounded-lg border border-border text-muted transition hover:bg-surface-2"
                >
                  <Plus size={16} />
                </button>
              </div>
            </div>
          </section>
        </div>

        <aside className="card h-fit p-6 xl:sticky xl:top-20">
          <p className="section-title mb-4">Resumen de simulación</p>
          <dl className="space-y-4 text-sm">
            <SummaryRow label="Plan administrativo · mensual" value={formatCop(ADMIN_MONTHLY_COP)} />
            <SummaryRow
              label={`Conductores adicionales · ${additionalDrivers} × ${formatCop(ADDITIONAL_DRIVER_ONETIME_COP)}`}
              value={formatCop(additionalDriversTotal)}
            />
            <div className="border-t border-border pt-4">
              <SummaryRow label="Pago inicial simulado" value={formatCop(initialTotal)} strong />
            </div>
            <div className="rounded-lg border border-border-soft bg-surface-2 p-3">
              <SummaryRow
                label="Mensualidad recurrente"
                value={`${formatCop(ADMIN_MONTHLY_COP)} / mes`}
                strong
              />
              <p className="mt-2 text-[11px] text-faint">
                La tarifa por conductores es única y no se repite cada mes.
              </p>
            </div>
          </dl>

          <button
            type="button"
            onClick={() => setPaymentSimulated(true)}
            className="btn-primary mt-5 w-full"
          >
            <CreditCard size={16} /> Simular pago
          </button>

          {paymentSimulated && (
            <div
              role="status"
              aria-live="polite"
              className="mt-4 flex items-start gap-2 rounded-lg border border-success/40 bg-success/10 p-3 text-xs text-success"
            >
              <CheckCircle2 size={16} className="mt-0.5 shrink-0" />
              <p>
                Simulación completada por {formatCop(initialTotal)}. No se realizó ningún cobro
                ni se guardó una suscripción.
              </p>
            </div>
          )}
        </aside>
      </div>
    </div>
  );
}

function SummaryRow({ label, value, strong = false }) {
  return (
    <div className="flex items-start justify-between gap-4">
      <dt className="text-muted">{label}</dt>
      <dd className={`shrink-0 text-right ${strong ? 'font-black text-text' : 'font-semibold text-text'}`}>
        {value}
      </dd>
    </div>
  );
}
