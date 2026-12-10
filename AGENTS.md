# Frontend and UI review requirement

The user requires every frontend, styling, layout, or UI change in this project to receive two independent reviews before delivery:

1. A frontend engineering reviewer checks implementation, responsiveness, accessibility semantics, interaction and regression risks.
2. A UI engineering reviewer checks rendered visuals, hierarchy, colors, contrast, spacing and consistency.

Use separate review agents when available. This is explicit authorization for these review delegations. Provide code and current screenshots. Fix identified issues autonomously, rerun relevant checks, and request re-review when the change affects the findings. Report remaining material limits honestly. Do not claim human review for AI agent reviews.

This requirement applies to GeelyFlutter, and persists across future changes.

## Shared vehicle paint

The user requires all views of the same vehicle to use the single saved vehicle paint selection. This includes the home page, map, profile, vehicle details, window model and health chassis body shell. Preserve glass, tires, lamps and cabin materials when tinting the exterior. Do not keep independent page-specific paint settings.
