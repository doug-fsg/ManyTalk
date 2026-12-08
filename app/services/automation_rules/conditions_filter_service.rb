require 'json'

class AutomationRules::ConditionsFilterService < FilterService
  ATTRIBUTE_MODEL = 'contact_attribute'.freeze

  def self.filter_keys
    @filter_keys ||= YAML.safe_load(
      File.read(Rails.root.join('lib/filters/filter_keys.yml'))
    )
  end

  def initialize(rule, conversation = nil, options = {})
    super([], nil)
    # assign rule, conversation and account to instance variables
    @rule = rule
    @conversation = conversation
    @account = conversation.account

    @filters = self.class.filter_keys

    @conversation_filters = @filters['conversations']
    @contact_filters = @filters['contacts']
    @message_filters = @filters['messages']
    @event_filters = @filters['events'] || {}

    @options = options
    @changed_attributes = options[:changed_attributes]
    @skip_validation = options[:skip_validation]
  end

  def perform
    return false unless rule_valid?

    @attribute_changed_query_filter = []

    @rule.conditions.each_with_index do |query_hash, current_index|
      @attribute_changed_query_filter << query_hash and next if query_hash['filter_operator'] == 'attribute_changed'

      apply_filter(query_hash, current_index)
    end

    records = base_relation.where(@query_string, @filter_values.with_indifferent_access)
    records = perform_attribute_changed_filter(records) if @attribute_changed_query_filter.any?

    records.any?
  rescue StandardError => e
    Rails.logger.error "Error in AutomationRules::ConditionsFilterService: #{e.message}"
    Rails.logger.info "AutomationRules::ConditionsFilterService failed while processing rule #{@rule.id} for conversation #{@conversation.id}"
    false
  end

  def rule_valid?
    return true if @skip_validation

    is_valid = AutomationRules::ConditionValidationService.new(@rule).perform
    Rails.logger.info "Automation rule condition validation failed for rule id: #{@rule.id}" unless is_valid
    @rule.authorization_error! unless is_valid

    is_valid
  end

  def filter_operation(query_hash, current_index)
    if query_hash[:filter_operator] == 'starts_with'
      @filter_values["value_#{current_index}"] = "#{string_filter_values(query_hash)}%"
      like_filter_string(query_hash[:filter_operator], current_index)
    else
      super
    end
  end

  def apply_filter(query_hash, current_index)
    if query_hash['attribute_key'] == 'monitor_id' || @event_filters[query_hash['attribute_key']]
      @query_string += event_attribute_query_string(query_hash.with_indifferent_access)
      return
    end

    conversation_filter = @conversation_filters[query_hash['attribute_key']]
    contact_filter = @contact_filters[query_hash['attribute_key']]
    message_filter = @message_filters[query_hash['attribute_key']]

    if conversation_filter
      with_filter_config(entity: 'Conversation', table_name: 'conversations') do
        @query_string += conversation_query_string(conversation_filter, query_hash.with_indifferent_access, current_index)
      end
    elsif contact_filter
      with_filter_config(entity: 'Contact', table_name: 'contacts') do
        @query_string += contact_query_string(contact_filter, query_hash.with_indifferent_access, current_index)
      end
    elsif message_filter
      @query_string += message_query_string(message_filter, query_hash.with_indifferent_access, current_index)
    elsif custom_attribute(query_hash['attribute_key'], @account, query_hash['custom_attribute_type'])
      # send table name according to attribute key right now we are supporting contact based custom attribute filter
      @query_string += custom_attribute_query(query_hash.with_indifferent_access, query_hash['custom_attribute_type'], current_index)
    end
  end

  # If attribute_changed type filter is present perform this against array
  def perform_attribute_changed_filter(records)
    @attribute_changed_records = []
    current_attribute_changed_record = base_relation
    filter_based_on_attribute_change(records, current_attribute_changed_record)

    @attribute_changed_records.uniq
  end

  # Loop through attribute_changed_query_filter
  def filter_based_on_attribute_change(records, current_attribute_changed_record)
    @attribute_changed_query_filter.each do |filter|
      @changed_attributes = @changed_attributes.with_indifferent_access
      changed_attribute = @changed_attributes[filter['attribute_key']].presence

      if changed_attribute[0].in?(filter['values']['from']) && changed_attribute[1].in?(filter['values']['to'])
        @attribute_changed_records = attribute_changed_filter_query(filter, records, current_attribute_changed_record)
      end
      current_attribute_changed_record = @attribute_changed_records
    end
  end

  # We intersect with the record if query_operator-AND is present and union if query_operator-OR is present
  def attribute_changed_filter_query(filter, records, current_attribute_changed_record)
    if filter['query_operator'] == 'AND'
      @attribute_changed_records + (current_attribute_changed_record & records)
    else
      @attribute_changed_records + (current_attribute_changed_record | records)
    end
  end

  def message_query_string(current_filter, query_hash, current_index)
    attribute_key = query_hash['attribute_key']
    query_operator = query_hash['query_operator']

    attribute_key = 'processed_message_content' if attribute_key == 'content'

    filter_operator_value = filter_operation(query_hash, current_index)

    case current_filter['attribute_type']
    when 'standard'
      if current_filter['data_type'] == 'text'
        " LOWER(messages.#{attribute_key}) #{filter_operator_value} #{query_operator} "
      else
        " messages.#{attribute_key} #{filter_operator_value} #{query_operator} "
      end
    end
  end

  # This will be used in future for contact automation rule
  def contact_query_string(current_filter, query_hash, current_index)
    attribute_key = query_hash['attribute_key']
    query_operator = query_hash['query_operator']

    case current_filter['attribute_type']
    when 'additional_attributes'
      filter_operator_value = filter_operation(query_hash, current_index)
      " contacts.additional_attributes ->> '#{attribute_key}' #{filter_operator_value} #{query_operator} "
    when 'standard'
      return " #{tag_filter_query(query_hash, current_index)} " if current_filter['data_type'] == 'labels'

      filter_operator_value = filter_operation(query_hash, current_index)
      " contacts.#{attribute_key} #{filter_operator_value} #{query_operator} "
    end
  end

  def conversation_query_string(current_filter, query_hash, current_index)
    attribute_key = query_hash['attribute_key']
    query_operator = query_hash['query_operator']

    case current_filter['attribute_type']
    when 'additional_attributes'
      filter_operator_value = filter_operation(query_hash, current_index)
      " #{filter_config[:table_name]}.additional_attributes ->> '#{attribute_key}' #{filter_operator_value} #{query_operator} "
    when 'standard'
      # Reuse FilterService#tag_filter_query (EXISTS on taggings/tags) — same path as listagem.
      # Never reference tags.id without a JOIN; that aborts the PG transaction under with_lock.
      return " #{tag_filter_query(query_hash, current_index)} " if current_filter['data_type'] == 'labels'

      filter_operator_value = filter_operation(query_hash, current_index)
      " #{filter_config[:table_name]}.#{attribute_key} #{filter_operator_value} #{query_operator} "
    end
  end

  def filter_config
    @filter_config || { entity: 'Conversation', table_name: 'conversations' }
  end

  def event_attribute_query_string(query_hash)
    query_operator = query_hash['query_operator']
    values = Array(query_hash['values']).map(&:to_s)
    actual = event_monitor_id.to_s
    included = actual.present? && values.include?(actual)
    matches = query_hash['filter_operator'] == 'not_equal_to' ? !included : included
    " #{matches ? 'TRUE' : 'FALSE'} #{query_operator} "
  end

  def event_monitor_id
    return @options[:monitor].id if @options[:monitor].respond_to?(:id)

    changed = @changed_attributes || @options[:changed_attributes]
    return if changed.blank?

    Array(changed.with_indifferent_access['monitor_id']).last
  end

  private

  def with_filter_config(entity:, table_name:)
    previous = @filter_config
    @filter_config = { entity: entity, table_name: table_name }
    yield
  ensure
    @filter_config = previous
  end

  def base_relation
    records = Conversation.where(id: @conversation.id).joins(
      'LEFT OUTER JOIN contacts on conversations.contact_id = contacts.id'
    )
    return records unless message_conditions?

    records = records.joins(
      'LEFT OUTER JOIN messages on messages.conversation_id = conversations.id'
    )
    records = records.where(messages: { id: @options[:message].id }) if @options[:message].present?
    records
  end

  def message_conditions?
    @rule.conditions.any? { |condition| @message_filters.key?(condition['attribute_key']) }
  end
end
