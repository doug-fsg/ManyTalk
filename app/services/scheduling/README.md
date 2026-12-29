# Horários disponíveis e reserva no Fluxo de Atendimento

Este módulo concentra as regras de vaga. O Fluxo de Atendimento só conduz a conversa e chama estes serviços.

## Onde configurar

- **Menu → Calendário** (`/activities`): ver reservas, tarefas e mensagens agendadas no mesmo lugar.
- **Calendário → Horários disponíveis**: criar tipos de horário, grade semanal, capacidade, antecedência, bloqueios e visibilidade.
- **Fluxo → nó Reservar horário**: o contato escolhe dia e hora pelo WhatsApp. O menu vai em texto com **1️⃣, 2️⃣…** e o contato responde com o número. Não usamos botões nem lista interativa.

Não misturar com a aba **Disparos programados** da régua (`workflow_schedules`).

## Ramos depois do nó

O nó não executa ação fixa depois da reserva. Monte o restante no grafo:

| Saída | Quando usar |
|-------|-------------|
| Concluído | Mensagem de confirmação, etiqueta, estágio no CRM |
| Sem horário disponível | Avisar o contato ou transferir para atendimento |
| Tempo esgotado | Encerrar com educação ou tentar de novo mais tarde |

O template `scheduling_booking` já traz esse desenho: boas-vindas, reserva, confirmação + etiqueta, aviso de falta de vaga e aviso de tempo esgotado.

Ao clonar o template, o sistema usa o primeiro tipo de horário ativo da conta. Crie um tipo em Calendário → Horários disponíveis antes de ativar o fluxo.

## Copy

Use **reserva**, **contato**, **horário** e **tipo de horário**. Evite termos de clínica. Na interface, fale em fluxo de atendimento e WhatsApp.
