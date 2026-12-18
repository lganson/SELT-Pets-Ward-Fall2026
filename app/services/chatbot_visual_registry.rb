# frozen_string_literal: true

# Extensible, schema-validated Visual Component Registry for Pet Tips' Adaptive Visual Intelligence Engine.
# Adding a new component only requires registering its schema + sanitizer here and adding a client renderer;
# PetTipsClient's prompt catalog and PetTipVisuals automatically pick it up.
class ChatbotVisualRegistry
  Entry = Data.define(:type, :label, :schema_doc, :sanitizer)

  ALLOWED_TONES = %w[good warn danger info accent warm].freeze
  PLAN_ENTRY_KINDS = %w[meal exercise play treat water rest weigh_in meds training grooming other].freeze
  SPECIES_OPTIONS = %w[dog cat].freeze
  FEEDING_LIFESTYLES = %w[weight_loss neutered_adult intact_adult active puppy_kitten senior].freeze
  CHART_KINDS = %w[line bar range].freeze
  DIAGRAM_PRIMITIVES = %w[rect circle ellipse line path text arrow].freeze
  SAFE_SVG_PATH = /\A[0-9\s.,MmLlHhVvCcSsQqTtAaZz+-]+\z/
  DIAGRAM_MAX_X = 600.0
  DIAGRAM_MAX_Y = 320.0

  @entries = {}

  class << self
    def register(type, label:, schema_doc:, &sanitizer)
      key = type.to_s
      @entries[key] = Entry.new(type: key, label: label, schema_doc: schema_doc, sanitizer: sanitizer)
    end

    def types
      @entries.keys
    end

    def labels
      @entries.transform_values(&:label)
    end

    def label_for(type)
      @entries[type.to_s]&.label || "Card"
    end

    def prompt_catalog
      @entries.values.each_with_index.map do |entry, idx|
        "#{idx + 1}) #{entry.type}: #{entry.schema_doc}"
      end.join("\n")
    end

    def sanitize(raw)
      return nil unless raw.is_a?(Hash)

      type = raw["type"].to_s.strip
      entry = @entries[type]
      return nil unless entry

      base = {
        type: type,
        title: str(raw["title"], 100),
        subtitle: str(raw["subtitle"], 160),
        caveat: str(raw["caveat"], 220),
        source: str(raw["source"], 120)
      }.compact

      entry.sanitizer.call(base, raw)
    end

    def str(value, max)
      text = value.to_s.strip
      text.present? ? text.truncate(max) : nil
    end

    def num(value, min: nil, max: nil)
      parsed = Float(value, exception: false)
      return nil if parsed.nil? || !parsed.finite?

      parsed = [ parsed, min ].max if min
      parsed = [ parsed, max ].min if max
      parsed
    end

    def safe_tone(tone, fallback)
      t = tone.to_s.strip.downcase
      ALLOWED_TONES.include?(t) ? t : fallback
    end
  end

  # 1. Full-day schedule timeline (required for plans, schedules, routines, weight-loss programs)
  register "daily_plan",
           label: "Daily plan",
           schema_doc: "(for full-day plans, routines, weight-loss schedules) " \
                       '{"type":"daily_plan","title":"...","subtitle":"...","targets":[{"label":"Daily food","value":"2 cups"}],' \
                       '"schedule":[{"time":"7:00 AM","kind":"meal|exercise|play|treat|water|rest|weigh_in|meds|training|grooming","title":"Breakfast","amount":"3/4 cup","detail":"..."}],"tips":["..."]}' do |base, raw|
    schedule = Array(raw["schedule"]).first(12).filter_map do |entry|
      next unless entry.is_a?(Hash)

      title = str(entry["title"], 60)
      next unless title

      kind = entry["kind"].to_s.strip.downcase.tr(" -", "__")
      {
        time: str(entry["time"], 14),
        kind: PLAN_ENTRY_KINDS.include?(kind) ? kind : "other",
        title: title,
        amount: str(entry["amount"], 48),
        detail: str(entry["detail"], 180)
      }.compact
    end
    next if schedule.size < 2

    targets = Array(raw["targets"]).first(4).filter_map do |target|
      next unless target.is_a?(Hash)

      label = str(target["label"], 30)
      value = str(target["value"], 36)
      { label: label, value: value } if label && value
    end
    tips = Array(raw["tips"]).first(4).filter_map { |tip| str(tip, 160) if tip.is_a?(String) }

    base.merge(targets: targets, schedule: schedule, tips: tips)
  end

  # 2. Per-pet meal / recipe visual builder
  register "meal_plan",
           label: "Meal plan",
           schema_doc: "(for dinner ideas, recipes, ingredient bowls, treats) " \
                       '{"type":"meal_plan","title":"...","subtitle":"...","meals":[{"pet_name":"Milo","dish":"...","tag":"Chicken-free","tone":"good",' \
                       '"ingredients":[{"name":"...","amount":"...","note":"..."}],"prep":"..."}]}' do |base, raw|
    meals = Array(raw["meals"]).first(4).filter_map do |meal|
      next unless meal.is_a?(Hash)

      dish = str(meal["dish"], 90)
      next unless dish

      ingredients = Array(meal["ingredients"]).first(8).filter_map do |ing|
        next unless ing.is_a?(Hash)

        name = str(ing["name"], 60)
        next unless name

        { name: name, amount: str(ing["amount"], 40), note: str(ing["note"], 50) }.compact
      end

      {
        pet_name: str(meal["pet_name"], 40),
        dish: dish,
        tag: str(meal["tag"], 36),
        tone: safe_tone(meal["tone"], "good"),
        ingredients: ingredients,
        prep: str(meal["prep"], 220)
      }.compact
    end
    meals.any? ? base.merge(meals: meals) : nil
  end

  # 3. Interactive daily feeding & calorie estimator (live client-side RER/MER calculation)
  register "feeding_calculator",
           label: "Feeding estimator",
           schema_doc: "(interactive calculator when user asks how much to feed or daily calories) " \
                       '{"type":"feeding_calculator","title":"Interactive daily feeding estimator","species":"dog|cat","pet_name":"...",' \
                       '"default_weight_lb":55,"default_lifestyle":"weight_loss|neutered_adult|intact_adult|active|puppy_kitten|senior",' \
                       '"default_kcal_per_cup":380,"caveat":"General energy estimate, not an individualized veterinary prescription."}' do |base, raw|
    species = raw["species"].to_s.strip.downcase
    species = "dog" unless SPECIES_OPTIONS.include?(species)
    min_lb, max_lb, fallback_lb = species == "cat" ? [ 4.0, 28.0, 10.0 ] : [ 4.0, 160.0, 45.0 ]
    weight_lb = (num(raw["default_weight_lb"], min: min_lb, max: max_lb) || fallback_lb).round(1)
    lifestyle = raw["default_lifestyle"].to_s.strip.downcase
    lifestyle = "neutered_adult" unless FEEDING_LIFESTYLES.include?(lifestyle)
    kcal_per_cup = (num(raw["default_kcal_per_cup"], min: 150, max: 700) || (species == "cat" ? 360 : 380)).round

    base.merge(
      title: base[:title].presence || "Interactive daily feeding estimator",
      species: species,
      pet_name: str(raw["pet_name"], 40),
      default_weight_lb: weight_lb,
      min_weight_lb: min_lb,
      max_weight_lb: max_lb,
      default_lifestyle: lifestyle,
      default_kcal_per_cup: kcal_per_cup,
      caveat: base[:caveat].presence || "General #{species} energy estimate using veterinary RER/MER formulas, not an individualized feeding prescription."
    ).compact
  end

  # 4. Interactive Body Condition Score (BCS 1-9) visual reference with dog/cat silhouettes
  register "body_condition",
           label: "Body condition",
           schema_doc: "(when assessing weight, overweight, underweight, or body condition) " \
                       '{"type":"body_condition","title":"Understanding your dog\'s body condition","species":"dog|cat","pet_name":"...",' \
                       '"highlight_score":5,"assessment":"...","caveat":"Illustrative reference only. Assess using both visual checks and gentle rib palpation with your vet."}' do |base, raw|
    species = raw["species"].to_s.strip.downcase
    species = "dog" unless SPECIES_OPTIONS.include?(species)
    score = num(raw["highlight_score"], min: 1, max: 9)&.round

    base.merge(
      title: base[:title].presence || "Understanding your #{species}'s body condition",
      species: species,
      pet_name: str(raw["pet_name"], 40),
      highlight_score: score,
      assessment: str(raw["assessment"], 220),
      caveat: base[:caveat].presence || "Illustrative reference only. Body condition should be assessed using both observation and hands-on palpation."
    ).compact
  end

  # 5. Apple Health-style quantitative data visualization (line, bar, or range with optional reference band)
  register "data_chart",
           label: "Chart",
           schema_doc: "(for real trends, age curves, breed size/lifespan comparisons, or reference ranges; never invent pet measurements) " \
                       '{"type":"data_chart","chart_kind":"line|bar|range","title":"...","subtitle":"...","unit":"yr|lb|kcal|min|%",' \
                       '"reference_band":{"min":40,"max":60,"label":"Typical adult range"},' \
                       '"points":[{"label":"1 yr","value":15,"min":12,"max":18,"detail":"...","tone":"accent|good|warn|danger"}],"source":"...","caveat":"..."}' do |base, raw|
    chart_kind = raw["chart_kind"].to_s.strip.downcase
    chart_kind = "bar" unless CHART_KINDS.include?(chart_kind)

    points = Array(raw["points"]).first(10).filter_map do |pt|
      next unless pt.is_a?(Hash)

      label = str(pt["label"], 36)
      value = num(pt["value"])
      min_v = num(pt["min"])
      max_v = num(pt["max"])
      next if label.blank?
      next if chart_kind == "range" && (min_v.nil? || max_v.nil?)
      next if chart_kind != "range" && value.nil?

      {
        label: label,
        value: value&.round(2),
        min: min_v&.round(2),
        max: max_v&.round(2),
        display: str(pt["display"], 32),
        detail: str(pt["detail"], 120),
        tone: safe_tone(pt["tone"], "accent")
      }.compact
    end
    next if points.size < 2

    ref = raw["reference_band"]
    reference_band = if ref.is_a?(Hash) && num(ref["min"]) && num(ref["max"]) && num(ref["max"]) > num(ref["min"])
                       {
                         min: num(ref["min"]).round(2),
                         max: num(ref["max"]).round(2),
                         label: str(ref["label"], 60)
                       }.compact
    end

    base.merge(
      chart_kind: chart_kind,
      unit: str(raw["unit"], 16),
      reference_band: reference_band,
      points: points
    ).compact
  end

  # 6. Developmental, vaccination, recovery, or food-transition timeline
  register "timeline",
           label: "Timeline",
           schema_doc: "(for vaccination schedules, puppy/kitten milestones, food transitions, or recovery stages) " \
                       '{"type":"timeline","title":"...","subtitle":"...","milestones":[{"marker":"6-8 wks","title":"...","detail":"...","tone":"good|warn|info"}],"caveat":"..."}' do |base, raw|
    milestones = Array(raw["milestones"]).first(8).filter_map do |m|
      next unless m.is_a?(Hash)

      title = str(m["title"], 70)
      next unless title

      {
        marker: str(m["marker"], 28) || "Stage",
        title: title,
        detail: str(m["detail"], 180),
        tone: safe_tone(m["tone"], "info")
      }.compact
    end
    milestones.size >= 2 ? base.merge(milestones: milestones) : nil
  end

  # 7. Constrained Declarative Educational Diagram Engine with interactive hotspots
  register "diagram",
           label: "Diagram",
           schema_doc: "(for body language, anatomy, nail-trim quick, spatial guides; safe SVG primitives in a 600x320 canvas + clickable hotspots) " \
                       '{"type":"diagram","title":"...","subtitle":"...","elements":[{"kind":"rect|circle|ellipse|line|path|arrow|text","x":120,"y":160,"w":80,"h":40,"r":24,"rx":40,"ry":24,"x2":220,"y2":160,"d":"M...","text":"...","tone":"accent|good|warn|danger|info","fill":false}],' \
                       '"hotspots":[{"x":240,"y":140,"label":"Quick","title":"Blood vessel inside nail","detail":"Trim well ahead of the pink quick to avoid bleeding.","tone":"danger"}],"caveat":"..."}' do |base, raw|
    elements = Array(raw["elements"]).first(28).filter_map do |el|
      next unless el.is_a?(Hash)

      kind = el["kind"].to_s.strip.downcase
      next unless DIAGRAM_PRIMITIVES.include?(kind)

      item = { kind: kind, tone: safe_tone(el["tone"], "info"), fill: ActiveModel::Type::Boolean.new.cast(el["fill"]) }
      case kind
      when "rect"
        x = num(el["x"], min: 0, max: DIAGRAM_MAX_X)
        y = num(el["y"], min: 0, max: DIAGRAM_MAX_Y)
        w = num(el["w"], min: 2, max: DIAGRAM_MAX_X)
        h = num(el["h"], min: 2, max: DIAGRAM_MAX_Y)
        next unless x && y && w && h

        item.merge!(x: x.round(1), y: y.round(1), w: w.round(1), h: h.round(1), rx: (num(el["rx"], min: 0, max: 40) || 8).round(1))
      when "circle"
        x = num(el["x"], min: 0, max: DIAGRAM_MAX_X)
        y = num(el["y"], min: 0, max: DIAGRAM_MAX_Y)
        r = num(el["r"], min: 2, max: 150)
        next unless x && y && r

        item.merge!(x: x.round(1), y: y.round(1), r: r.round(1))
      when "ellipse"
        x = num(el["x"], min: 0, max: DIAGRAM_MAX_X)
        y = num(el["y"], min: 0, max: DIAGRAM_MAX_Y)
        rx = num(el["rx"], min: 2, max: 280)
        ry = num(el["ry"], min: 2, max: 150)
        next unless x && y && rx && ry

        item.merge!(x: x.round(1), y: y.round(1), rx: rx.round(1), ry: ry.round(1))
      when "line", "arrow"
        x = num(el["x"], min: 0, max: DIAGRAM_MAX_X)
        y = num(el["y"], min: 0, max: DIAGRAM_MAX_Y)
        x2 = num(el["x2"], min: 0, max: DIAGRAM_MAX_X)
        y2 = num(el["y2"], min: 0, max: DIAGRAM_MAX_Y)
        next unless x && y && x2 && y2

        item.merge!(x: x.round(1), y: y.round(1), x2: x2.round(1), y2: y2.round(1))
      when "path"
        d = el["d"].to_s.strip
        next if d.blank? || d.length > 600 || !d.match?(SAFE_SVG_PATH)

        item[:d] = d
      when "text"
        x = num(el["x"], min: 0, max: DIAGRAM_MAX_X)
        y = num(el["y"], min: 0, max: DIAGRAM_MAX_Y)
        txt = str(el["text"], 48)
        next unless x && y && txt

        item.merge!(x: x.round(1), y: y.round(1), text: txt)
      end
      item
    end

    hotspots = Array(raw["hotspots"]).first(8).filter_map do |hs|
      next unless hs.is_a?(Hash)

      x = num(hs["x"], min: 16, max: DIAGRAM_MAX_X - 16)
      y = num(hs["y"], min: 16, max: DIAGRAM_MAX_Y - 16)
      label = str(hs["label"], 32)
      detail = str(hs["detail"], 200)
      next unless x && y && label && detail

      {
        x: x.round(1),
        y: y.round(1),
        label: label,
        title: str(hs["title"], 70) || label,
        detail: detail,
        tone: safe_tone(hs["tone"], "accent")
      }
    end

    next if elements.empty? && hotspots.empty?

    base.merge(width: DIAGRAM_MAX_X.to_i, height: DIAGRAM_MAX_Y.to_i, elements: elements, hotspots: hotspots)
  end

  # 8. Checklist (vet lab report breakdown, warning signs, or interactive training/packing list)
  register "checklist",
           label: "Checklist",
           schema_doc: "(for vet PDF findings, warning signs, or interactive training/packing lists) " \
                       '{"type":"checklist","title":"...","subtitle":"...","interactive":false,"items":[{"label":"...","value":"...","detail":"...","tone":"good|warn|danger|info"}]}' do |base, raw|
    items = Array(raw["items"]).first(8).filter_map do |item|
      next unless item.is_a?(Hash)

      label = str(item["label"], 80)
      next unless label

      {
        label: label,
        value: str(item["value"], 48),
        detail: str(item["detail"], 180),
        tone: safe_tone(item["tone"], "info")
      }.compact
    end
    next if items.empty?

    interactive = ActiveModel::Type::Boolean.new.cast(raw["interactive"])
    base.merge(interactive: interactive, items: items)
  end

  # 9. Side-by-side comparison (breeds, safe vs unsafe foods, pros vs cons)
  register "comparison",
           label: "Comparison",
           schema_doc: "(for breed comparisons, safe vs unsafe foods, pros vs cons) " \
                       '{"type":"comparison","title":"...","subtitle":"...","columns":[{"heading":"...","tone":"good|warn|danger|info","items":[{"label":"...","detail":"..."}]}]}' do |base, raw|
    cols = Array(raw["columns"]).first(3).filter_map do |col|
      next unless col.is_a?(Hash)

      heading = str(col["heading"], 60)
      items = Array(col["items"]).first(6).filter_map do |item|
        next unless item.is_a?(Hash)

        label = str(item["label"], 70)
        next unless label

        { label: label, detail: str(item["detail"], 140) }.compact
      end
      next if heading.blank? || items.empty?

      { heading: heading, tone: safe_tone(col["tone"], "info"), items: items }
    end
    cols.any? ? base.merge(columns: cols) : nil
  end

  # 10. Sequential numbered guide (brushing teeth, nail trimming, teaching sit, cat intros)
  register "steps",
           label: "Step-by-step",
           schema_doc: "(for sequential how-to instructions: brushing teeth, training, grooming) " \
                       '{"type":"steps","title":"...","subtitle":"...","steps":[{"badge":"Step 1","title":"...","detail":"..."}]}' do |base, raw|
    steps = Array(raw["steps"]).first(6).filter_map do |step|
      next unless step.is_a?(Hash)

      title = str(step["title"], 80)
      next unless title

      { badge: str(step["badge"], 28), title: title, detail: str(step["detail"], 200) }.compact
    end
    steps.any? ? base.merge(steps: steps) : nil
  end

  # 11. Apple Health tabular-numeral metrics strip
  register "metrics",
           label: "Daily targets",
           schema_doc: "(for concise numeric targets: daily walks, hydration, sleep, portions) " \
                       '{"type":"metrics","title":"...","subtitle":"...","items":[{"value":"60 min","label":"Daily Walks","detail":"...","tone":"accent|warm|good"}]}' do |base, raw|
    items = Array(raw["items"]).first(6).filter_map do |item|
      next unless item.is_a?(Hash)

      val = str(item["value"], 36)
      lbl = str(item["label"], 50)
      next unless val && lbl

      { value: val, label: lbl, detail: str(item["detail"], 90), tone: safe_tone(item["tone"], "accent") }.compact
    end
    items.any? ? base.merge(items: items) : nil
  end
end
