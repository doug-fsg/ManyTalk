# frozen_string_literal: true

class Seeders::ConversationMonitorSeeder
  SEED_EMAIL_DOMAIN = 'monitores.seed.acme'

  MONITORS = [
    {
      key: :refund,
      name: 'Pedidos de reembolso',
      condition: 'O cliente pede o dinheiro de volta de um pagamento já feito, incluindo cobrança duplicada. ' \
                 'Ignore dúvidas sobre a política e pedidos de desconto.',
      icon: 'arrow-clockwise',
      icon_color: '#8B5CF6'
    },
    {
      key: :cancellation,
      name: 'Intenção de cancelar',
      condition: 'O cliente diz que pretende cancelar, não vai renovar ou vai parar de usar o produto. ' \
                 'Ignore redução de assentos e cancelamentos revertidos na mesma conversa.',
      icon: 'archive',
      icon_color: '#EC4899'
    },
    {
      key: :delivery_delay,
      name: 'Atraso na entrega',
      condition: 'O cliente reclama que o pedido não chegou no prazo, está atrasado ou ainda não recebeu a encomenda. ' \
                 'Ignore perguntas genéricas sobre rastreio quando o cliente já recebeu o produto.',
      icon: 'mail-unread',
      icon_color: '#EF4444'
    },
    {
      key: :login,
      name: 'Problemas de login',
      condition: 'O cliente diz que não consegue entrar na conta, incluindo senha e código de verificação que não chega. ' \
                 'Ignore quem já está logado e só quer trocar a senha.',
      icon: 'lock-closed',
      icon_color: '#F59E0B'
    },
    {
      key: :escalation,
      name: 'Pedido de transferência',
      condition: 'O cliente pede explicitamente um humano, gerente ou especialista. ' \
                 'Ignore quem só pergunta se há alguém disponível, sem pedir transferência.',
      icon: 'headset-add',
      icon_color: '#8B5CF6'
    }
  ].freeze

  SCENARIOS = [
    {
      key: :refund_duplicate,
      contact_name: 'Mariana Duarte',
      created_days_ago: 2,
      monitors: %i[refund],
      status: :resolved,
      messages: [
        { incoming: true, body: 'Boa tarde. Estou olhando o extrato do cartão e apareceram duas cobranças idênticas da ' \
                                  'assinatura deste mês, no valor de R$ 297,00. Eu autorizei apenas uma vez. Preciso que ' \
                                  'estornem a duplicata o quanto antes, porque o limite do cartão está comprometido.' },
        { incoming: false, body: 'Olá, Mariana! Sinto muito pelo transtorno. Vou verificar as cobranças no sistema agora.' },
        { incoming: true, body: 'Já faz três dias que abri chamado no banco e me mandaram falar com vocês primeiro. Não quero ' \
                                  'desconto na próxima fatura — quero o valor devolvido na conta, por favor.' },
        { incoming: false, body: 'Encontrei a duplicidade. Abri solicitação de reembolso integral da segunda cobrança. ' \
                                  'O prazo de retorno é de 5 a 7 dias úteis no cartão.' },
        { incoming: true, body: 'Perfeito, fico no aguardo do comprovante por e-mail. Obrigada.' }
      ]
    },
    {
      key: :cancel_subscription,
      contact_name: 'Ricardo Almeida',
      created_days_ago: 4,
      monitors: %i[cancellation],
      status: :open,
      messages: [
        { incoming: true, body: 'Pessoal, depois de dois anos usando a plataforma decidimos migrar o time inteiro para ' \
                                  'outro fornecedor. Não vamos renovar o contrato anual que vence no dia 20. Como faço ' \
                                  'para encerrar a conta corporativa e parar de ser cobrado automaticamente?' },
        { incoming: false, body: 'Olá, Ricardo. Lamento ver vocês partindo. Posso te explicar o processo de cancelamento ' \
                                  'e o que acontece com os dados.' },
        { incoming: true, body: 'A decisão já está tomada pela diretoria. Não é downgrade de plano nem redução de usuários: ' \
                                  'é cancelamento total. Preciso de confirmação por escrito de que não haverá nova cobrança.' },
        { incoming: false, body: 'Entendido. Vou registrar o pedido de rescisão e enviar o passo a passo para exportar ' \
                                  'relatórios antes do encerramento.' }
      ]
    },
    {
      key: :delivery_late,
      contact_name: 'Fernanda Costa',
      created_days_ago: 1,
      monitors: %i[delivery_delay escalation],
      status: :open,
      messages: [
        { incoming: true, body: 'Comprei no site na Black Friday com entrega prometida em até 7 dias úteis. Já se passaram ' \
                                  '15 dias e o rastreio continua parado em "objeto postado" na mesma cidade há uma semana. ' \
                                  'O presente era para o aniversário do meu filho no sábado e não chegou.' },
        { incoming: false, body: 'Fernanda, peço desculpas pela frustração. Vou acionar a transportadora com urgência.' },
        { incoming: true, body: 'Não adianta só pedir desculpas. Quero saber onde está o pacote e uma data real. Se não ' \
                                  'resolver hoje, preciso falar com um supervisor ou alguém que possa reenviar o pedido.' },
        { incoming: false, body: 'Registrei prioridade alta no protocolo da transportadora. Retorno em até 2 horas com ' \
                                  'posição atualizada.' },
        { incoming: true, body: 'Fico no aguardo. Meu pedido é o #45821.' }
      ]
    },
    {
      key: :login_mfa,
      contact_name: 'Thiago Nunes',
      created_days_ago: 5,
      monitors: %i[login],
      status: :pending,
      messages: [
        { incoming: true, body: 'Não consigo acessar o painel desde ontem à noite. Digito e-mail e senha corretos e a ' \
                                  'tela fica carregando até dar erro genérico. Tentei recuperar senha e o link expira antes ' \
                                  'de eu conseguir clicar.' },
        { incoming: false, body: 'Thiago, vamos revisar seu acesso. Você chegou a receber algum código de verificação?' },
        { incoming: true, body: 'O sistema pede código no celular terminado em 88, mas nada chega — nem SMS nem WhatsApp. ' \
                                  'Já confirmei que não é bloqueio da operadora. Preciso entrar hoje porque tenho campanha ' \
                                  'agendada para disparar às 18h.' },
        { incoming: false, body: 'Vou resetar o segundo fator manualmente após validar sua identidade. Pode confirmar o ' \
                                  'CNPJ cadastrado?' }
      ]
    },
    {
      key: :escalation_angry,
      contact_name: 'Juliana Rocha',
      created_days_ago: 3,
      monitors: %i[escalation],
      status: :open,
      messages: [
        { incoming: true, body: 'Estou há 40 minutos na fila do chat e as respostas são sempre copiar e colar. Meu ponto ' \
                                  'de venda sumiu do mapa após a atualização e estou perdendo clientes agora.' },
        { incoming: false, body: 'Juliana, entendo a urgência. Pode enviar o ID da loja para eu consultar?' },
        { incoming: true, body: 'Já enviei duas vezes. Quero um atendente humano responsável pelo assunto ou o gerente ' \
                                  'da conta. Não vou fechar este chamado até alguém com autorização resolver.' },
        { incoming: false, body: 'Vou escalar para o time de suporte N2 com prioridade crítica.' }
      ]
    },
    {
      key: :refund_and_cancel,
      contact_name: 'Paulo Henrique Silva',
      created_days_ago: 6,
      monitors: %i[refund cancellation],
      status: :resolved,
      messages: [
        { incoming: true, body: 'Contratei o plano empresarial mês passado achando que teria integração com ERP. Descobri ' \
                                  'que a funcionalidade ainda não existe para o meu segmento. Quero cancelar e receber ' \
                                  'proporcional dos 11 meses pagos antecipadamente de volta.' },
        { incoming: false, body: 'Paulo, obrigado pelo contexto. Vou verificar elegibilidade de reembolso proporcional ' \
                                  'junto ao financeiro.' },
        { incoming: true, body: 'Não tenho interesse em crédito na plataforma. O reembolso precisa voltar na mesma forma ' \
                                  'de pagamento. E confirmem por favor que a renovação automática já foi desligada.' },
        { incoming: false, body: 'Registrei cancelamento com solicitação de estorno. O financeiro responde em até 48h.' }
      ]
    },
    {
      key: :neutral_tracking,
      contact_name: 'Ana Beatriz Lima',
      created_days_ago: 2,
      monitors: [],
      status: :resolved,
      messages: [
        { incoming: true, body: 'Oi! Recebi o e-mail de rastreio ontem e o pacote chegou hoje de manhã. Só queria saber ' \
                                  'como avaliar a entrega no marketplace. Parabéns pela embalagem, veio tudo certinho.' },
        { incoming: false, body: 'Que bom que chegou bem, Ana! Enviei o link de avaliação no seu e-mail cadastrado.' },
        { incoming: true, body: 'Obrigada, já avaliei com 5 estrelas.' }
      ]
    },
    {
      key: :pricing_question,
      contact_name: 'Carlos Mendes',
      created_days_ago: 7,
      monitors: [],
      status: :resolved,
      messages: [
        { incoming: true, body: 'Bom dia. Estamos comparando planos para 15 atendentes. Qual a diferença prática entre ' \
                                  'Profissional e Enterprise para relatórios customizados? Ainda não somos clientes.' },
        { incoming: false, body: 'Carlos, posso agendar uma demonstração com o time comercial. Os relatórios avançados ' \
                                  'fazem parte do Enterprise.' },
        { incoming: true, body: 'Por enquanto só precisava da tabela de preços para orçamento interno. Envio o PDF?' }
      ]
    }
  ].freeze

  def initialize(account:, inbox:, user:)
    @account = account
    @inbox = inbox
    @user = user
  end

  def perform!
    enable_features!
    monitors_by_key = upsert_monitors!
    SCENARIOS.each do |scenario|
      seed_scenario!(scenario, monitors_by_key)
    end
    Rails.logger.info "[ConversationMonitorSeeder] Monitores: #{@account.conversation_monitors.count}, " \
                      "avaliações matched: #{ConversationMonitorEvaluation.matched.where(account_id: @account.id).count}"
  end

  private

  def enable_features!
    @account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
  end

  def upsert_monitors!
    MONITORS.each_with_object({}) do |definition, result|
      monitor = @account.conversation_monitors.find_or_initialize_by(name: definition[:name])
      monitor.assign_attributes(
        condition: definition[:condition],
        threshold: ConversationMonitor::DEFAULT_THRESHOLD,
        icon: definition[:icon],
        icon_color: definition[:icon_color],
        user: @user,
        paused_at: nil
      )
      monitor.save!
      result[definition[:key]] = monitor
    end
  end

  def seed_scenario!(scenario, monitors_by_key)
    email = "#{scenario[:key]}@#{SEED_EMAIL_DOMAIN}"
    contact_inbox = ContactInboxWithContactBuilder.new(
      source_id: "seed-#{scenario[:key]}",
      inbox: @inbox,
      contact_attributes: { name: scenario[:contact_name], email: email }
    ).perform

    conversation = @account.conversations
                           .where(inbox_id: @inbox.id)
                           .where("additional_attributes->>'monitor_seed' = ?", scenario[:key].to_s)
                           .first

    if conversation
      if conversation.messages.where(private: false).count < scenario[:messages].size
        seed_messages!(conversation, scenario[:messages])
        backdate_conversation!(conversation, scenario[:created_days_ago])
      end
    else
      conversation = Conversation.create!(
        account: @account,
        inbox: @inbox,
        contact: contact_inbox.contact,
        contact_inbox: contact_inbox,
        assignee: @user,
        status: scenario[:status],
        additional_attributes: { 'monitor_seed' => scenario[:key].to_s }
      )
      seed_messages!(conversation, scenario[:messages])
      backdate_conversation!(conversation, scenario[:created_days_ago])
    end

    upsert_evaluations!(conversation, scenario, monitors_by_key)
  end

  def seed_messages!(conversation, messages)
    messages.each_with_index do |entry, index|
      next if conversation.messages.where(private: false, content: entry[:body]).exists?

      sender = entry[:incoming] ? conversation.contact : @user
      message_type = entry[:incoming] ? :incoming : :outgoing

      Message.create!(
        account: @account,
        inbox: @inbox,
        conversation: conversation,
        sender: sender,
        message_type: message_type,
        content: entry[:body],
        private: false
      )
    end
  end

  def backdate_conversation!(conversation, days_ago)
    created = days_ago.days.ago.change(hour: 10, min: 15)
    conversation.update_columns(created_at: created, updated_at: created)

    conversation.messages.where(private: false).order(:id).each_with_index do |message, index|
      timestamp = created + (index * 12).minutes
      message.update_columns(created_at: timestamp, updated_at: timestamp)
    end
  end

  def upsert_evaluations!(conversation, scenario, monitors_by_key)
    matched_at = conversation.created_at + 45.minutes
    score = 0.75 + (scenario[:key].to_s.bytes.sum % 20) / 100.0

    scenario[:monitors].each do |monitor_key|
      monitor = monitors_by_key[monitor_key]
      next unless monitor

      evaluation = monitor.evaluations.find_or_initialize_by(conversation_id: conversation.id)
      evaluation.assign_attributes(
        account_id: @account.id,
        status: 'matched',
        score: score.clamp(0.0, 1.0),
        matched_at: matched_at,
        evaluated_at: matched_at
      )
      evaluation.save!
    end
  end
end